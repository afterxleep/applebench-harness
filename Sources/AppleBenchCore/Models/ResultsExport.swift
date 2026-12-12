import Foundation

/// Machine-readable renderings of a set of runs.
///
/// The CLI's table output is for a human at a terminal. These are the formats
/// something downstream consumes — a leaderboard, a spreadsheet, or the
/// benchmark pages on the site — so the numbers published anywhere trace back
/// to `result.json` files rather than to a hand-maintained copy.
///
/// Raw variables stay raw. Absent data stays absent: a run that reported no
/// token usage exports an empty `total_tokens` cell, never a zero.
///
/// The one derived quantity here is the AppleBench score, and it is
/// derived *here* on purpose. The site's charts and tables read these exports;
/// if points were computed in the page template instead, the published number
/// and the data it links to could disagree. See ``AppleBenchScore``.
public enum ResultsExport {
    /// The category a run is reported under: a run scored on likeness is a
    /// design task, whatever category its task file was written with.
    static func reportedCategory(of result: BenchmarkRunResult) -> BenchmarkCategory? {
        AppleBenchScore.similarity(of: result) != nil ? .design : result.category
    }

    /// Column order for `csv(for:)`, also used as the header row.
    /// `cost_usd` is what the agent CLI said the caller was billed;
    /// `list_cost_usd` is the same run priced at the model owner's published
    /// rate. They are separate columns because they answer different
    /// questions, and only the second is comparable between two models. See
    /// ``ModelCatalog``.
    static let csvColumns = [
        "task", "category", "difficulty", "agent", "model", "effort", "passed",
        "duration_seconds", "agent_termination", "input_tokens", "output_tokens",
        "cache_read_tokens", "cache_write_tokens", "prompt_tokens",
        "total_tokens", "cost_usd", "list_cost_usd", "files_changed", "insertions", "deletions",
        "face_value", "points", "similarity",
        "graders", "grader_summaries", "run_id",
    ]

    /// RFC 4180 CSV, one row per run, in the given order. `face_value` is the
    /// task's weight and `points` what the run earned against it;
    /// without a weight for the task both cells stay empty.
    public static func csv(
        for results: [BenchmarkRunResult],
        catalog: ModelCatalog? = nil,
        weights: [String: Int] = [:]
    ) -> String {
        var lines = [csvColumns.joined(separator: ",")]
        for result in results {
            let weight = weights[result.task]
            let fields: [String] = [
                result.task,
                reportedCategory(of: result)?.rawValue ?? "",
                result.difficulty.map(String.init) ?? "",
                result.agent.agent,
                result.agent.model ?? "",
                result.agent.effort ?? "",
                result.result.passed ? "true" : "false",
                String(format: "%.1f", result.result.durationSeconds),
                result.result.agentTermination.rawValue,
                result.usage.inputTokens.map(String.init) ?? "",
                result.usage.outputTokens.map(String.init) ?? "",
                result.usage.cacheReadTokens.map(String.init) ?? "",
                result.usage.cacheWriteTokens.map(String.init) ?? "",
                result.usage.promptTokens.map(String.init) ?? "",
                result.usage.totalTokens.map(String.init) ?? "",
                result.usage.estimatedCostUSD.map { String(format: "%.4f", $0) } ?? "",
                catalog?.listCostUSD(model: result.agent.model, usage: result.usage)
                    .map { String(format: "%.4f", $0) } ?? "",
                String(result.git.filesChanged),
                String(result.git.insertions),
                String(result.git.deletions),
                weight.map(String.init) ?? "",
                AppleBenchScore.points(for: result, weight: weight).map(String.init) ?? "",
                AppleBenchScore.similarity(of: result).map { String(format: "%.1f", $0) } ?? "",
                result.graders.map { "\($0.name)=\($0.passed ? "P" : "F")" }.joined(separator: ";"),
                result.graders.map { "\($0.name):\($0.summary)" }.joined(separator: " | "),
                result.runID,
            ]
            lines.append(fields.map(escapeCSV).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// A field is quoted when it contains a delimiter, a quote, or a newline;
    /// embedded quotes are doubled. Without this a grader summary carrying a
    /// compiler error would split into extra columns.
    static func escapeCSV(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else {
            return field
        }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// Aggregate JSON: headline totals, per-category totals, per-configuration
    /// totals, and every run. Suitable to commit alongside a published report.
    /// `weights` supplies the task weights the score is computed
    /// from; they are recorded in the export so every published number can be
    /// recomputed from the file itself.
    public static func json(
        for results: [BenchmarkRunResult],
        attempt: AttemptSelection = .all,
        catalog: ModelCatalog? = nil,
        weights: [String: Int] = [:]
    ) throws -> Data {
        let document = Summary(results: results, attempt: attempt, catalog: catalog, weights: weights)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(document)
    }

    // MARK: - Aggregation

    public struct Summary: Encodable {
        public var total: Int
        public var passed: Int
        public var completionRate: Double
        public var score: AppleBenchScore.Total
        /// Which attempt counted, when a task was run more than once. Recorded
        /// because the headline moves with it and the runs cannot say it.
        public var attempt: String
        /// How this run was reasoned and what it would cost at list price.
        /// Absent when no catalog was supplied, rather than guessed.
        public var reasoning: [ReasoningTotals]?
        /// The task weights this score was computed from, keyed by
        /// task identifier. Recorded so the export is self-describing: when a
        /// later model changes the weights, readers can tell what this score
        /// was measured against.
        public var taskWeights: [String: Int]
        public var categories: [CategoryTotals]
        public var configurations: [ConfigurationTotals]
        public var runs: [BenchmarkRunResult]

        enum CodingKeys: String, CodingKey {
            case total, passed, score, attempt, reasoning, categories, configurations, runs
            case completionRate = "completion_rate"
            case taskWeights = "task_weights"
        }

        public init(
            results: [BenchmarkRunResult],
            attempt: AttemptSelection = .all,
            catalog: ModelCatalog? = nil,
            weights: [String: Int] = [:]
        ) {
            total = results.count
            passed = results.count { $0.result.passed }
            completionRate = results.isEmpty ? 0 : Double(passed) / Double(results.count)
            score = AppleBenchScore.total(for: results, weights: weights)
            self.attempt = attempt.rawValue
            reasoning = catalog.map { ReasoningTotals.all(for: results, catalog: $0) }
            taskWeights = weights

            // `uncategorized` is an explicit bucket rather than a silent drop:
            // a run whose task predates the category schema still counts.
            let grouped = Dictionary(grouping: results) { reportedCategory(of: $0)?.rawValue ?? "uncategorized" }
            // Declaration order, not alphabetical: a reader works down from
            // the narrow capabilities to the ones that combine them, and
            // `composition` — the whole-feature tasks — reads last.
            let order = BenchmarkCategory.allCases.map(\.rawValue)
            func rank(_ category: String) -> Int {
                order.firstIndex(of: category) ?? order.count
            }
            categories = grouped
                .map { CategoryTotals(category: $0.key, results: $0.value, weights: weights) }
                .sorted { (rank($0.category), $0.category) < (rank($1.category), $1.category) }

            let byConfiguration = Dictionary(grouping: results) { result in
                result.agent.model.map { "\(result.agent.agent) · \($0)" } ?? result.agent.agent
            }
            configurations = byConfiguration
                .map { ConfigurationTotals(label: $0.key, results: $0.value, weights: weights) }
                .sorted { $0.label < $1.label }

            runs = results.sorted { $0.task < $1.task }
        }
    }

    /// What each model was asked to do, and what that would cost anyone.
    ///
    /// Two runs of the same model at different reasoning effort are different
    /// measurements, and effort moves both the score and the bill — so a
    /// report that does not state it cannot be reproduced or compared. This
    /// says, per model: the effort requested, the strongest the model exposes,
    /// and the run priced at the owner's list rate rather than at whatever the
    /// caller's plan happened to charge.
    public struct ReasoningTotals: Encodable {
        public var model: String
        /// The effort requested, or `nil` where the run took the provider
        /// default. `nil` is a fact about the run, not a missing value.
        public var effort: String?
        /// The strongest effort the model exposes, from the pinned catalog.
        /// `nil` where the model exposes no effort ladder at all — in which
        /// case "maximum effort" is not a setting that exists for it.
        public var maximumEffort: String?
        /// True only when the run asked for the strongest setting available.
        /// A model with no ladder cannot satisfy this and reports `false`
        /// rather than a flattering `true`.
        public var atMaximumEffort: Bool
        public var runs: Int
        public var inputTokens: Int?
        public var outputTokens: Int?
        /// Prompt tokens served from cache. Most of an agentic run's prompt,
        /// and priced at their own much lower rate.
        public var cacheReadTokens: Int?
        public var cacheWriteTokens: Int?
        /// Priced from tokens at the model owner's list rate, cached prompt
        /// tokens included at the cached rate.
        public var listCostUSD: Double?
        /// What the agent CLI said the caller was billed. Kept beside the list
        /// price rather than replaced by it, because the difference between
        /// the two is itself worth seeing.
        public var reportedCostUSD: Double?
        public var priceSource: String
        public var priceRetrieved: String

        enum CodingKeys: String, CodingKey {
            case model, effort, runs
            case maximumEffort = "maximum_effort"
            case atMaximumEffort = "at_maximum_effort"
            case inputTokens = "input_tokens"
            case outputTokens = "output_tokens"
            case cacheReadTokens = "cache_read_tokens"
            case cacheWriteTokens = "cache_write_tokens"
            case listCostUSD = "list_cost_usd"
            case reportedCostUSD = "reported_cost_usd"
            case priceSource = "price_source"
            case priceRetrieved = "price_retrieved"
        }

        /// `effort` and `maximum_effort` are written even when absent.
        ///
        /// The default encoder drops a nil, which would leave a reader unable
        /// to tell "this run requested no effort setting" from "this report
        /// predates effort being recorded". An explicit null says which.
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(model, forKey: .model)
            try container.encode(effort, forKey: .effort)
            try container.encode(maximumEffort, forKey: .maximumEffort)
            try container.encode(atMaximumEffort, forKey: .atMaximumEffort)
            try container.encode(runs, forKey: .runs)
            try container.encodeIfPresent(inputTokens, forKey: .inputTokens)
            try container.encodeIfPresent(outputTokens, forKey: .outputTokens)
            try container.encodeIfPresent(cacheReadTokens, forKey: .cacheReadTokens)
            try container.encodeIfPresent(cacheWriteTokens, forKey: .cacheWriteTokens)
            try container.encodeIfPresent(listCostUSD, forKey: .listCostUSD)
            try container.encodeIfPresent(reportedCostUSD, forKey: .reportedCostUSD)
            try container.encode(priceSource, forKey: .priceSource)
            try container.encode(priceRetrieved, forKey: .priceRetrieved)
        }

        static func all(
            for results: [BenchmarkRunResult],
            catalog: ModelCatalog
        ) -> [ReasoningTotals] {
            // Keyed on model *and* effort: the same model at two efforts is
            // two measurements, and folding them together would report a
            // blended cost that describes neither.
            let grouped = Dictionary(grouping: results) { result in
                Key(model: result.agent.model ?? "unknown", effort: result.agent.effort)
            }
            return grouped.map { key, runs in
                let entry = catalog.entry(for: key.model)
                let input = runs.compactMap(\.usage.inputTokens)
                let output = runs.compactMap(\.usage.outputTokens)
                let reported = runs.compactMap(\.usage.estimatedCostUSD)
                let cacheRead = runs.compactMap(\.usage.cacheReadTokens)
                let cacheWrite = runs.compactMap(\.usage.cacheWriteTokens)
                let listed = runs.compactMap {
                    catalog.listCostUSD(model: $0.agent.model, usage: $0.usage)
                }
                return ReasoningTotals(
                    model: key.model,
                    effort: key.effort,
                    maximumEffort: entry?.maximumEffort,
                    atMaximumEffort: entry?.maximumEffort != nil && key.effort == entry?.maximumEffort,
                    runs: runs.count,
                    inputTokens: input.isEmpty ? nil : input.reduce(0, +),
                    outputTokens: output.isEmpty ? nil : output.reduce(0, +),
                    cacheReadTokens: cacheRead.isEmpty ? nil : cacheRead.reduce(0, +),
                    cacheWriteTokens: cacheWrite.isEmpty ? nil : cacheWrite.reduce(0, +),
                    listCostUSD: listed.isEmpty ? nil : listed.reduce(0, +),
                    reportedCostUSD: reported.isEmpty ? nil : reported.reduce(0, +),
                    priceSource: catalog.source,
                    priceRetrieved: catalog.retrieved
                )
            }
            .sorted { ($0.model, $0.effort ?? "") < ($1.model, $1.effort ?? "") }
        }

        private struct Key: Hashable {
            var model: String
            var effort: String?
        }
    }

    public struct CategoryTotals: Encodable {
        public var category: String
        public var total: Int
        public var passed: Int
        public var completionRate: Double
        public var score: AppleBenchScore.Total

        enum CodingKeys: String, CodingKey {
            case category, total, passed, score
            case completionRate = "completion_rate"
        }

        init(category: String, results: [BenchmarkRunResult], weights: [String: Int]) {
            self.category = category
            total = results.count
            passed = results.count { $0.result.passed }
            completionRate = results.isEmpty ? 0 : Double(passed) / Double(results.count)
            score = AppleBenchScore.total(for: results, weights: weights)
        }
    }

    public struct ConfigurationTotals: Encodable {
        public var label: String
        public var agent: String
        public var model: String?
        public var total: Int
        public var passed: Int
        public var completionRate: Double
        public var score: AppleBenchScore.Total
        public var medianDurationSeconds: Double?
        /// Summed only over runs that reported the value; `nil` when none did.
        public var totalTokens: Int?
        public var totalCostUSD: Double?
        public var costPerSolvedTaskUSD: Double?

        enum CodingKeys: String, CodingKey {
            case label, agent, model, total, passed, score
            case completionRate = "completion_rate"
            case medianDurationSeconds = "median_duration_seconds"
            case totalTokens = "total_tokens"
            case totalCostUSD = "total_cost_usd"
            case costPerSolvedTaskUSD = "cost_per_solved_task_usd"
        }

        init(label: String, results: [BenchmarkRunResult], weights: [String: Int]) {
            self.label = label
            agent = results.first?.agent.agent ?? ""
            model = results.first?.agent.model
            total = results.count
            passed = results.count { $0.result.passed }
            completionRate = results.isEmpty ? 0 : Double(passed) / Double(results.count)
            score = AppleBenchScore.total(for: results, weights: weights)
            medianDurationSeconds = Self.median(results.map(\.result.durationSeconds))

            let tokens = results.compactMap(\.usage.totalTokens)
            totalTokens = tokens.isEmpty ? nil : tokens.reduce(0, +)
            let costs = results.compactMap(\.usage.estimatedCostUSD)
            totalCostUSD = costs.isEmpty ? nil : costs.reduce(0, +)
            costPerSolvedTaskUSD = (totalCostUSD.map { passed > 0 ? $0 / Double(passed) : nil }) ?? nil
        }

        static func median(_ values: [Double]) -> Double? {
            guard !values.isEmpty else { return nil }
            let sorted = values.sorted()
            let middle = sorted.count / 2
            return sorted.count.isMultiple(of: 2)
                ? (sorted[middle - 1] + sorted[middle]) / 2
                : sorted[middle]
        }
    }
}
