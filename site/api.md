---
title: API
permalink: /api/
kicker: AppleBench / API
lede: >-
  The published scores as JSON. Read-only, no key, open to any origin.
description: >-
  A public, read-only JSON API for AppleBench model scores on the current
  Gold Suite.
---
{% assign suite = site.data.suite_revisions | where: "current", true | first %}

The API serves the same numbers as the [results page]({{ '/benchmarks/' | relative_url }}),
for the current suite ({{ suite.name }}). It is rebuilt every time results are
published, and responses may be cached for up to five minutes.

## Scores

```bash
curl {{ site.url }}/api/v1/scores.json
```

Every model on the current suite, ranked as the leaderboard ranks them. Equal
scores share a rank and are listed cheapest first.

| Field | Meaning |
|---|---|
| `suite` | The suite revision the scores were measured on: `id`, `name`, `tasks`. |
| `generated` | When the API was built (UTC). |
| `models[].rank` | Position on the leaderboard. |
| `models[].slug` | Stable identifier, used in the model URL. |
| `models[].model` | Full provider-qualified model id. |
| `models[].name` | Display name. |
| `models[].effort` | Reasoning effort the model ran at, or `null` for the default. |
| `models[].score` | AppleBench score: earned and `available` totals, and `percentage`. |
| `models[].pass_rate`, `passed`, `total` | Tasks completed to a verified result. |
| `models[].total_cost_usd` | Recorded cost of the full run. |
| `models[].cost_per_solved_task_usd` | Cost divided by tasks passed. |
| `models[].median_duration_seconds` | Median time per task. |
| `models[].results_page` | The model's full results page. |
| `models[].url` | The model's API endpoint. |

## One model

```bash
curl {{ site.url }}/api/v1/models/<slug>.json
```

The same fields as in the scores list, plus `categories` (pass counts and score
for each area of Apple development) and `configurations` (agent and model
for each run configuration).

Unknown slugs return 404.
