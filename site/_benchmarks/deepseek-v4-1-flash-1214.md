---
title: "DeepSeek V4.1 Flash 1214, 182/186 passed"
date: 2026-12-19
suite: gold
suite_revision: "2026-12-07"
attempt: "latest"
data: deepseek-v4-1-flash-1214
model: "deepseek/deepseek-v4.1-flash-1214"
harness: "opencode 2.4.4"
tasks: 186
passed: 182
description: >-
  AppleBench results for DeepSeek V4.1 Flash 1214 on the Gold Suite:
  182 of 186 tasks completed to a verified result (97.8% pass rate),
  with cost, active time, per-category results,
  and every task.
---

## Near the top of the board, for three dollars

DeepSeek V4.1 Flash 1214 passed 182 of the 186 tasks in the Gold Suite and scored 19,773 of 20,600 points (95.99%). That puts it fifth of the twelve models we have measured, a fraction of a point behind Gemini 4 Hydrogen (96.42%) and Sonnet 5.5 (96.70%), and ahead of GPT-6.1 Terra, GLM 5.3 Flash, Grok 4.7 and Amazon Ergo 1.0. The whole suite, all 186 tasks, cost **$2.99**.

Several models score higher, but none of them comes close on price. The same suite cost $21.71 on Sonnet 5.5, $50.10 on Opus 5.5, $65.72 on Gemini 4 Hydrogen and $247.24 on Grok 4.7. DeepSeek is about 7 times cheaper than Sonnet, 17 times cheaper than Opus, 22 times cheaper than Hydrogen and 83 times cheaper than Grok, It finishes within about two points of the first three and more than four points ahead of Grok. It earned about 6,600 points per dollar. Sonnet earned about 900 and Opus about 400. The only cheaper priced result on the board is Haiku 5.5 at $2.23, which scored 84.5%, more than eleven points lower.

The cost per task is small enough to round to nothing. The median task cost a third of a cent, and 145 of the 186 cost less than one cent. The most expensive task was design-007, a dense music-player screen built from a picture, at $0.78. Most of that cost went on the screenshot-and-fix loop the design tasks require.

### The design tasks

The eight design-to-code tasks are where a cheap model would be expected to fall short. The model gets a picture of an iPhone screen and has to rebuild it in SwiftUI, then check its own work against the picture, screenshot after screenshot. DeepSeek scored **773 of 800** on them. Only GPT-6.2 Sol (788) did better. Opus 5.5 scored 744, Sonnet 5.5 721, Grok 4.7 686 and Gemini 4 Hydrogen 662. Five of the eight screens scored a perfect 100. On the three dense screens it scored 83, 97 and 93.

All eight design tasks cost $1.88 together. Grok 4.7 spent $78.66 on the same eight, 42 times more, and scored 87 points lower.

### What it got wrong

Four tasks failed:
- **composition-002:** its expense ledger let a malformed CSV row or an invalid euro amount through when it should have rejected it.
- **storekit-002:** its purchase watcher could not be restarted after being stopped.
- **g2-locale-001:** it sorted "Bengtsson" before "Åberg" in an English locale.
- **ops-007:** the task asked for a fresh simulator to be booted; it listed the available devices but never booted one.

These are ordinary mistakes in otherwise working code, not a pattern of giving up. No task was left unattempted, and the model made a real change in every run.

### Speed

The suite took 7.4 hours of agent time, about 2.4 minutes per task. That is slower than the Anthropic models (Sonnet 5.5 took 4.2 hours, Opus 5.5 4.8), and faster than Gemini 4 Hydrogen (10.3), GLM 5.3 Flash (19.3) and Grok 4.7 (20.1).

### How it was run

All 186 tasks were run on 19 and 20 December 2026, one at a time, with OpenCode 2.4.4 on Xcode 27.3 and the iOS 27.3 simulator. The model was called as `openrouter/deepseek/deepseek-v4.1-flash-1214` through OpenRouter, at `high` effort, the default OpenRouter lists for this model. DeepSeek does not serve this model on OpenRouter itself. OpenRouter spreads requests across many third-party hosts, some of them running quantized weights, so this result is what a developer gets through OpenRouter, not necessarily what DeepSeek's own deployment would score. Cost is OpenRouter's list price of $0.15 in, $0.60 out and $0.003 cached read per million tokens. OpenRouter's actual bill for the run matched it to within a cent.

Every run was reviewed before publication: its diff, its graders and its recorded commands. No run read a solution, a withheld test, another run or anything in the operator's home folder. No run changed a test to make it pass. ui-auto-005 counts its second attempt, because the first was cut short when the simulator failed to launch the app before the model's tests could run.

No other model on the board comes within five points of the leaders for anything like this price. Haiku 5.5 costs a little less and scores eleven points lower; everything that scores higher costs at least seven times as much.
