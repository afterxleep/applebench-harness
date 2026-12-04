---
title: "Amazon Ergo 1.0, 172/178 passed"
date: 2026-12-02
suite: gold
suite_revision: "2026-11-28"
attempt: "latest"
data: amazon-ergo-1-0
model: "amazon/ergo-1.0"
harness: "opencode, opencode 2.3.2"
tasks: 178
passed: 172
description: >-
  AppleBench results for Amazon Ergo 1.0 on the Gold Suite:
  172 of 178 tasks completed to a verified result (96.6% pass rate),
  with cost, active time, per-category results,
  and every task.
---
This report uses the latest valid attempt for each task.

**4 December 2026: first run.** All 178 tasks were run on 2 to 4 December, one at a time, calling `amazon/ergo-1.0` through OpenRouter. Ergo always reasons and offers no effort levels, so it ran at its only setting. Cost is computed from the list price ($1 in, $3 out, $0.03 cached read per million tokens).

Every run was reviewed. Eleven runs that failed only because the agent tried to look outside its workspace, and was refused by the sandbox with nothing coming back, are scored on their tests, which all passed. One run that failed because the provider ran out of credit was run again.

The six failures: `coredata-004` (does not build), `ui-auto-010` (UI test for the notification prompt), `foundationmodels-010` (11 of 13 tests), and three end-to-end tasks: `composition-001` (one of four UI tests), `composition-002` (one of five UI tests) and `composition-005` (four of six unit tests).
