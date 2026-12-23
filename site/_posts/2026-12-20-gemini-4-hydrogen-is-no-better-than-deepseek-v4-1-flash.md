---
title: "Gemini 4 Hydrogen is no better than DeepSeek V4.1 Flash at iOS work. It just costs 22x more."
date: 2026-12-20
lede: "DeepSeek V4.1 Flash scored 96.0% on AppleBench and passed 182 of 186 Apple-platform tasks. Gemini 4 Hydrogen, one place above it, scored 96.4%. DeepSeek ran the whole suite for $2.99. Gemini cost $65.72."
image:
  path: /assets/img/blog/deepseek-v4-1-flash-vs-gemini-4-hydrogen-social.png
  width: 3200
  height: 1800
---

> **Run details**<br>
> Suite: AppleBench Gold Suite 1.4 (released 7 December 2026)<br>
> Tasks: 186, including 5 end-to-end jobs and 8 design-to-code tasks<br>
> Scoring: 100 points a task, 500 an end-to-end job; a design-to-code task earns its likeness score, 0 to 100<br>
> Effort: each model's default (DeepSeek V4.1 Flash: high, OpenRouter's listed default)<br>
> Route: OpenRouter, which serves this model from third-party hosts<br>
> Cost: list price per request, including cached input and reasoning<br>
> Results as of: 20 December 2026

![DeepSeek V4.1 Flash against Gemini 4 Hydrogen: 96.0% against 96.4% on score, $2.99 against $65.72 to run all 186 tasks]({{ '/assets/img/blog/deepseek-v4-1-flash-vs-gemini-4-hydrogen.png' | relative_url }})

## The price is the story

Most models on the AppleBench leaderboard can do real iOS work now. What separates them is what that work costs, and no model we've tested gets near this score at this price.

DeepSeek finished fifth of twelve. It passed four of the five end-to-end jobs and every design-to-code task. The run cost $2.99, about 1.6 cents a task. That includes the design tasks, where models burn most of their money.

| Model | Score | Passed | End-to-end | Suite cost | Cost per point |
|---|---|---|---|---|---|
| GPT-6.2 Sol | 99.0% | 184/186 | 5/5 | $18.82 | $0.19 |
| Opus 5.5 | 98.3% | 183/186 | 5/5 | $50.10 | $0.51 |
| Sonnet 5.5 | 96.7% | 184/186 | 4/5 | $21.71 | $0.22 |
| Gemini 4 Hydrogen | 96.4% | 184/186 | 4/5 | $65.72 | $0.68 |
| **DeepSeek V4.1 Flash** | **96.0%** | **182/186** | **4/5** | **$2.99** | **$0.031** |
| GPT-6.1 Terra | 94.8% | 180/186 | 4/5 | $6.55 | $0.069 |
| GLM 5.3 Flash | 92.4% | 179/186 | 3/5 | $15.32 | $0.17 |
| Grok 4.7 | 91.7% | 178/186 | 3/5 | $247.24 | $2.70 |
| Amazon Ergo 1.0 | 90.8% | 180/186 | 2/5 | $57.95 | $0.64 |
| Haiku 5.5 | 84.5% | 171/186 | 1/5 | $2.23 | $0.026 |

A point of score costs DeepSeek about 3 cents. Sol pays 19 cents, Sonnet 22, Opus 51 and Grok 4.7 $2.70, 87 times as much. Only Haiku 5.5 pays less per point, and it scores 11.5 points lower and passed one of the five end-to-end jobs.

## Cheap, not lazy

A low bill usually means a model that quits early. It reads a little, writes a short patch and stops. DeepSeek works the way the frontier models do.

On a typical code task it made 8 model requests, the same as GPT-6.2 Sol. It read about 103k tokens of context and wrote about 2.8k tokens of output and reasoning. That's a bit more than Sol or Sonnet, and nowhere near Grok 4.7, which read about 350k and wrote about 16k. Every run made a real change. None was left unattempted.

The savings come from the price list. OpenRouter lists this model at $0.15 per million input tokens and $0.60 per million output tokens. Re-reading the conversation from cache costs $0.003 per million. Sonnet and Sol pay $0.10 for that, more than 30 times as much, and Grok pays $0.50. Across the suite DeepSeek read 209 million tokens, 94% of them from cache, and all that re-reading cost about 60 cents.

## The design tasks

Design-to-code is the hardest test for a cheap model. Each task hands the model a picture of an iPhone screen. The model builds it in SwiftUI, captures the running app, compares, and repeats until it matches. Those loops run long, and that's where every other model's bill grows.

DeepSeek scored 773 of 800, second only to GPT-6.2 Sol at 788. Opus 5.5 scored 744, Sonnet 5.5 721, Grok 4.7 686 and Gemini 4 Hydrogen 662.

All eight cost $1.88. Grok spent $78.66 on the same eight and scored 87 points lower.

## Where it fell short

It failed four tasks: one end-to-end job, one StoreKit task, one localization task and one operations task. In each case the work was nearly there: one requirement missed in an otherwise complete solution.

These are the slips a reviewer catches in a pull request, not signs of a model out of its depth.

## Caveats

DeepSeek doesn't serve this model on OpenRouter itself. OpenRouter spread our requests across third-party hosts, some running quantized weights. This result is what you get through OpenRouter today. DeepSeek's own deployment could score differently, and so could a single fixed host.

It's also not fast. The suite took about 7.4 hours of agent time, against 4 to 5 for the Anthropic models.

Every run was checked before publishing. No run reached a solution, a withheld test, another run or anything outside its own workspace, and no test was changed to make it pass.

## Verdict

When the last few points matter, GPT-6.2 Sol and Opus 5.5 are still the picks. For everything else, start with DeepSeek V4.1 Flash. It does iOS work within a point of Sonnet 5.5 and Gemini 4 Hydrogen, rebuilds designs better than every model but one, and costs a fraction of any of them.

One Sonnet run buys seven runs of the full suite on DeepSeek. One Grok run buys 82.

Full results and every task are at [applebench.dev/benchmarks/deepseek-v4-1-flash-1214]({{ '/benchmarks/deepseek-v4-1-flash-1214/' | relative_url }}).
