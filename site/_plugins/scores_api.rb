# frozen_string_literal: true

require "json"

# Builds the public scores API (/api/v1/) from the same data the homepage
# leaderboard reads. Inclusion and ranking mirror
# _includes/leaderboard-scores.html; Scripts/check-api.py fails the build when
# the two disagree.
module ScoresAPI
  API_DIR = "api/v1"

  class JSONPage < Jekyll::PageWithoutAFile
    def initialize(site, dir, name, payload)
      super(site, site.source, dir, name)
      self.content = JSON.pretty_generate(payload) + "\n"
      data["layout"] = nil
      data["sitemap"] = false
    end
  end

  class Generator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      suite = Array(site.data["suite_revisions"]).find { |s| s["current"] }
      return unless suite

      entries = ranked_entries(site, suite)
      base = "#{site.config['url']}#{site.baseurl}/#{API_DIR}"

      models = entries.map do |entry|
        summary = entry[:summary].merge("url" => "#{base}/models/#{entry[:slug]}.json")
        site.pages << JSONPage.new(site, "#{API_DIR}/models", "#{entry[:slug]}.json",
                                   summary.merge(entry[:detail]).merge("suite" => suite_info(suite)))
        summary
      end

      site.pages << JSONPage.new(site, API_DIR, "scores.json", {
        "suite" => suite_info(suite),
        "generated" => site.time.utc.iso8601,
        "models" => models
      })
    end

    private

    def suite_info(suite)
      { "id" => suite["id"], "name" => suite["name"], "tasks" => suite["gold_tasks"] }
    end

    def ranked_entries(site, suite)
      docs = site.collections["benchmarks"]&.docs || []
      entries = docs.filter_map do |doc|
        slug = doc.data["data"]
        rows = site.data.dig("benchmarks", slug)
        report = site.data.dig("reports", slug)
        next unless rows && report
        next unless doc.data["suite_revision"].to_s == suite["id"].to_s && rows.size == suite["gold_tasks"]

        build_entry(site, doc, slug, rows, report)
      end

      # Same order as the leaderboard: score descending, equal scores cheapest first.
      entries.sort_by! { |e| [-e[:score_key], e[:list_cost_cents]] }
      previous = nil
      entries.each_with_index do |entry, index|
        # Equal scores share a rank.
        rank = previous && previous[:score_key] == entry[:score_key] ? previous[:rank] : index + 1
        entry[:rank] = rank
        entry[:summary] = { "rank" => rank }.merge(entry[:summary])
        previous = entry
      end
    end

    def build_entry(site, doc, slug, rows, report)
      model = doc.data["model"].to_s
      config = Array(report["configurations"]).first || {}
      score = report["score"] || {}
      available = score["available"].to_i
      # Integer division, as Liquid's divided_by does on the leaderboard.
      score_key = available.positive? ? (score["points"].to_i * 10_000) / available : 0
      list_cost = rows.sum { |row| row["list_cost_usd"].to_f }

      {
        slug: slug,
        score_key: score_key,
        list_cost_cents: (list_cost * 100).round,
        summary: {
          "slug" => slug,
          "model" => model,
          "name" => display_name(site, model),
          "effort" => Array(report["reasoning"]).map { |r| r["effort"] }.compact.first,
          "score" => {
            "points" => score["points"],
            "available" => score["available"],
            "percentage" => score["percentage"]
          },
          "pass_rate" => report["completion_rate"],
          "passed" => report["passed"],
          "total" => Array(report["runs"]).size,
          "total_cost_usd" => config["total_cost_usd"],
          "cost_per_solved_task_usd" => config["cost_per_solved_task_usd"],
          "median_duration_seconds" => config["median_duration_seconds"],
          "results_page" => "#{site.config['url']}#{site.baseurl}#{doc.url}"
        },
        detail: {
          "categories" => Array(report["categories"]).map do |c|
            c.slice("category", "passed", "total", "completion_rate").merge(
              "score" => (c["score"] || {}).slice("points", "available", "percentage")
            )
          end,
          "configurations" => Array(report["configurations"]).map do |c|
            c.slice("agent", "model", "passed", "total", "completion_rate", "total_cost_usd",
                    "cost_per_solved_task_usd", "median_duration_seconds", "total_tokens")
          end
        }
      }
    end

    # Public names identify the model, never the routing gateway.
    def display_name(site, model)
      name = site.data.dig("model_names", model) || model.split("/").last
      name.to_s.delete_prefix("openrouter/")
    end
  end
end
