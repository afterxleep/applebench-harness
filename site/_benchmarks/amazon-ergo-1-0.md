---
title: "Amazon Ergo 1.0, 180/186 passed"
date: 2026-12-02
suite: gold
suite_revision: "2026-12-07"
attempt: "latest"
data: amazon-ergo-1-0
model: "amazon-bedrock/global.amazon.ergo-1.0, amazon/ergo-1.0"
harness: "opencode, opencode 2.3.2, opencode 2.4.4"
tasks: 186
passed: 180
description: >-
  AppleBench results for Amazon Ergo 1.0 on the Gold Suite:
  180 of 186 tasks completed to a verified result (96.8% pass rate),
  with cost, active time, per-category results,
  and every task.
---
**7 December 2026: Gold Suite 1.4.** Eight design-to-code tasks join the suite, 186 tasks in all. In each, the model is handed a picture of one iPhone screen and builds it in SwiftUI, and the running app is scored from 0 to 100 on how closely it matches. Amazon Ergo 1.0 scored 712 of 800: 497 of 500 on the five everyday screens and 215 of 300 on the three dense ones (100, 100, 99, 100, 98, 60, 83, 72 in task order). Ergo takes no image input, so it never saw the picture: it measured it with scripts of its own (text recognition and pixel sampling) and built the screen from those numbers, which is why these eight tasks cost more than the other 178 together. Results here mix two routes: design-001 to -005 ran through OpenRouter and design-006 to -008 through Amazon Bedrock (`amazon-bedrock/global.amazon.ergo-1.0`), both at the model's only setting. design-002 was first scored 0 because the grader's reading of the screen came back incomplete; read again, every expected text was there, and it counts at its measured 100. design-008 was run twice: the first attempt was cut off by a provider outage and does not count. The 178 earlier results are carried over unchanged.

**4 December 2026: first run.** All 178 tasks were run on 2 to 4 December, one at a time, calling `amazon/ergo-1.0` through OpenRouter. Ergo always reasons and offers no effort levels, so it ran at its only setting. Cost is computed from the list price ($1 in, $3 out, $0.03 cached read per million tokens).

Every run was reviewed. Eleven runs that failed only because the agent tried to look outside its workspace, and was refused by the sandbox with nothing coming back, are scored on their tests, which all passed. One run that failed because the provider ran out of credit was run again.

The six failures: `coredata-004` (does not build), `ui-auto-010` (UI test for the notification prompt), `foundationmodels-010` (11 of 13 tests), and three end-to-end tasks: `composition-001` (one of four UI tests), `composition-002` (one of five UI tests) and `composition-005` (four of six unit tests).
