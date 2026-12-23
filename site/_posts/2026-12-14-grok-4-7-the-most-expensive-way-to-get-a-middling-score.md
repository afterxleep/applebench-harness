---
title: "Grok 4.7: the most expensive way to get a middling score"
date: 2026-12-14
lede: "Grok 4.7 passed 178 of 186 Apple-platform tasks, so it can do the work. It also cost $247.24 for the suite, 13 times GPT-6.2 Sol, which scored higher. Every model that beat it cost less."
---

> **Run details**<br>
> Suite: AppleBench Gold Suite 1.4 (released 7 December 2026)<br>
> Tasks: 186, including 5 end-to-end jobs and 8 design-to-code tasks<br>
> Scoring: 100 points a task, 500 an end-to-end job; a design-to-code task earns its likeness score, 0 to 100<br>
> Effort: each model's default (Grok 4.7: high, xAI's documented default)<br>
> Cost: model-owner list price per request, including cached input, reasoning and long-context rates<br>
> Results as of: 14 December 2026

Is Grok 4.7 useless for iOS work? No. It passed 178 of 186 tasks and scored 91.7%, seventh of eleven models. It passed all 14 concurrency tasks, all 14 SwiftData tasks, every widget and App Intents task, 9 of 10 Core Data tasks, and rebuilt six of the eight design screens closely enough to score 81 or better.

It's just the worst deal on the leaderboard by a wide margin. The run cost $247.24 at list price. The next most expensive model, Gemini 4 Hydrogen, cost $65.72. Every one of the six models that scored higher than Grok cost less.

| Model | Score | Passed | End-to-end | Suite cost | Cost per point |
|---|---|---|---|---|---|
| GPT-6.2 Sol | 99.0% | 184/186 | 5/5 | $18.82 | $0.19 |
| Opus 5.5 | 98.3% | 183/186 | 5/5 | $50.10 | $0.51 |
| Sonnet 5.5 | 96.7% | 184/186 | 4/5 | $21.71 | $0.22 |
| Gemini 4 Hydrogen | 96.4% | 184/186 | 4/5 | $65.72 | $0.68 |
| GPT-6.1 Terra | 94.8% | 180/186 | 4/5 | $6.55 | $0.07 |
| GLM 5.3 Flash | 92.4% | 179/186 | 3/5 | $15.32 | $0.17 |
| **Grok 4.7** | **91.7%** | **178/186** | **3/5** | **$247.24** | **$2.70** |
| Amazon Ergo 1.0 | 90.8% | 180/186 | 2/5 | $57.95 | $0.64 |

GPT-6.1 Terra scored three points more for $6.55, under a thirtieth of Grok's bill. GLM 5.3 Flash, sold at a fraction of Grok's price, scored slightly higher for $15.32.

## Where it fell short

Grok failed eight tasks: two of the five end-to-end jobs (`composition-001` and `composition-002`), two Foundation Models tasks, and one each in Core Data, StoreKit, operations and UI automation. On the design-to-code tasks it scored 686 of 800: 480 of 500 on the five everyday screens, but 61, 81 and 64 on the three dense ones. GPT-6.2 Sol scored 788.

It was also slow. A typical task took Grok 5.1 minutes, against 2.2 for Sol and 1.8 for Sonnet 5.5, and the whole suite took about 25 hours of model time. Sol took 9.

## Where the money goes

Grok's list price isn't extreme: $2 per million input tokens, $6 per million output, the same input price as GPT-6.2 Sol and Sonnet 5.5. The bill comes from how much it reads and how much it pays to read it again.

**It runs long conversations.** On the 178 code tasks, a typical Grok task took 12 model requests and read 351k tokens in all. Sol took 8 requests and read 82k; Sonnet took 6 and read 81k. Grok's conversation grows by about 2.6k tokens a turn, twice as fast as the others', because it writes more: about 16k tokens of output and reasoning on a typical task, against 1.4k for Sol.

**Re-reading is expensive on xAI.** Every request re-sends the conversation so far, and most of it comes from the provider's cache. xAI charges $0.50 per million cached tokens. Sol and Sonnet pay $0.10, and Gemini $0.075. Grok read 291 million cached tokens over the suite, and that re-reading is 61% of what its code tasks cost.

**Long requests cost double.** xAI doubles every Grok 4.7 rate once a request's prompt passes 200,000 tokens. Grok went past that 260 times, mostly on the design-to-code tasks, where it worked its way through long sessions of building, capturing and comparing screens. Those requests added $32.51. GLM 5.3 Flash and Gemini 4 Hydrogen sent requests that long too, but their prices don't change with length.

| Model | Requests per task | Read per task | Written per task | Cached rate per M |
|---|---|---|---|---|
| Grok 4.7 | 12 | 351k | 15.9k | $0.50 |
| GLM 5.3 Flash | 18 | 344k | 11.7k | $0.03 |
| Gemini 4 Hydrogen | 14 | 516k | 9.2k | $0.075 |
| GPT-6.2 Sol | 8 | 82k | 1.4k | $0.10 |
| Sonnet 5.5 | 6 | 81k | 2.1k | $0.10 |

Medians over the 178 code tasks. "Written" counts output and reasoning.

GLM 5.3 Flash works the same way, with even more requests and about as much reading, and it costs $15.32 because its cached rate is $0.03. Grok has GLM's habits at a frontier model's price.

## A correction

Until today AppleBench showed Grok's suite cost as $189.36. That figure left out 4.2 million reasoning tokens, which xAI bills at the output rate ($25.38), and the doubled rates on the 260 long requests ($32.51). We found it while checking Grok's token counts against what OpenCode, the agent harness, recorded for each request. Priced per request with both included, our figure matches OpenCode's to within 20 cents, the difference being two runs whose logs don't add up to their recorded totals.

The same omission affected every model, by between 1% and 42%. Every model has now been repriced from its recorded requests, older posts carry a dated correction, and no score changed. The [methodology]({{ '/methodology/' | relative_url }}) describes how cost is computed.

## Verdict

Grok 4.7 can do iOS work. It solves most of what we gave it, and nothing in its results suggests it can't be trusted with a routine task. But for this kind of agentic coding it is a poor buy: it scores like the middle of the pack, takes twice as long as the leaders, and costs between four and nearly forty times as much as models that score higher. If you're paying per token, there's no task on this suite where Grok is the sensible choice.

Full results and every task are at [applebench.dev/benchmarks/grok-4-7]({{ '/benchmarks/grok-4-7/' | relative_url }}).
