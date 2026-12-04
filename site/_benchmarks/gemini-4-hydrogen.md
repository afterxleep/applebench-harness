---
title: "Gemini 4 Hydrogen, 176/178 passed"
date: 2026-12-02
suite: gold
suite_revision: "2026-11-28"
attempt: "latest"
data: gemini-4-hydrogen
model: "google/gemini-4-hydrogen"
harness: "opencode, opencode 2.3.2"
tasks: 178
passed: 176
description: >-
  AppleBench results for Gemini 4 Hydrogen on the Gold Suite:
  176 of 178 tasks completed to a verified result (98.9% pass rate),
  with cost, active time, per-category results,
  and every task.
---
This report uses the latest valid attempt for each task.

**3 December 2026: first run.** All 178 tasks were run on 2 and 3 December, one at a time, calling `google/gemini-4-hydrogen` through OpenRouter at `medium` effort, the default OpenRouter lists for the model; OpenCode sends no effort setting, so the provider default applied. It ran on OpenCode 2.3.2. Cost is computed from the list price ($1.50 in, $7.50 out, $0.075 cached read per million tokens). It shared the machine with two other models' runs, each on its own simulator, so its active times were measured under heavier load than earlier models'.

Every run was reviewed. Two runs failed only because the simulator could not launch the app for the baseline check while the graded test passed; `ui-auto-003` and `ui-auto-008` were run again and passed. No run reached protected task material, and the network allowed the model provider only.

The two failures: `ops-002` (the test summary leaves out the total test count) and `composition-002` (one of seven unit tests fails, on malformed CSV input).
