---
title: "GLM 5.3 Flash does 97% of Sonnet 5.5's iOS work for 69% of the price"
date: 2026-11-13
lede: "On 186 real Apple-platform tasks, the two models pass almost the same work. Sonnet is faster and a little more reliable on feature work; GLM costs about two thirds as much."
---

> **Correction, 14 December 2026.** The costs below left out reasoning tokens, which providers bill at the output rate, and the higher rates some providers charge for very long requests. Every model has been repriced from its recorded requests; no score changed. Corrected: Sonnet 5.5 cost $21.71 (not $19.35) and GLM 5.3 Flash $15.32 (not $13.40), or $0.225 and $0.166 per percentage point. On the 178 code tasks GLM cost $9.96 against Sonnet's $19.63, still about half; on the eight design tasks $5.36 against $2.08.

> **Run details**<br>
> Suite: AppleBench Gold Suite 1.4 (released 7 December 2026)<br>
> Tasks: 186, including 5 end-to-end jobs and 8 design tasks<br>
> Scoring: 100 points a task, 500 an end-to-end job; a design task earns its likeness score, 0 to 100<br>
> Effort: each provider's default (Sonnet 5.5: high, GLM 5.3 Flash: max)<br>
> Cost: model-owner list price, including cached input<br>
> Results as of: 7 December 2026
>
> This post was first written on Gold Suite 1.2 (148 tasks) and has been updated to Gold Suite 1.4. Numbers from different suite versions aren't directly comparable.

If you hand an iOS bug to a coding agent, does it matter whether Claude Sonnet 5.5 or GLM 5.3 Flash is behind it? On AppleBench, a little in what gets done, and a lot in how long you wait. Sonnet passed 184 of 186 tasks and GLM 179. Sonnet's run cost $19.35 at list price and GLM's $13.40. GLM took more than two and a half times as long on a typical task.

![AppleBench score: Sonnet 5.5 96.7%, GLM 5.3 Flash 92.4%]({{ '/assets/img/blog/score.svg' | relative_url }})

## What we ran

AppleBench Gold Suite 1.4 is 186 tasks on real Xcode projects: crashes, broken builds, state that leaks between screens, Swift concurrency bugs, SwiftData and Core Data, StoreKit, HealthKit, widgets, Live Activities, layouts that break at large text sizes, UI tests to write, the iOS 27 SDK frameworks, operational work such as driving simulators and signing builds, and eight design tasks where the model builds a screen from a picture. A task passes only when the harness's own graders agree: a build, unit and UI tests that are kept from the agent wherever the task is a fix, runtime checks on a simulator, and checks on the commands the agent actually ran. Every agent runs in a sandbox that keeps it away from the answers.

Both models ran through OpenCode, one task at a time, at each provider's default effort: `high` for Sonnet, through Anthropic's API, and `max` for GLM, through OpenRouter. We ran Sonnet at `high`, Anthropic's default, on purpose. Every step above it doubles or quadruples the bill, which is hard to justify for everyday coding work.

## The numbers

| | **Sonnet 5.5** | **GLM 5.3 Flash** |
|---|---|---|
| Tasks passed | 184 / 186 | 179 / 186 |
| AppleBench score | 96.7% | 92.4% |
| Hardest tasks passed (difficulty 8–10) | 49 / 50 | 46 / 50 |
| Design (8 screens, of 800) | 721 | 725 |
| Total cost (list price) | $19.35 | $13.40 |
| Cost per percentage point | $0.200 | $0.145 |
| Median time per task | 107 s | 285 s |
| Slowest tenth of tasks took over | 224 s | 1,010 s |

Every task is worth 100 points and every end-to-end job 500, the same for every model, so a model's score depends only on its own runs.

## Where they differ

The two models solve the same work in seven of ten categories: every build, interaction, layout, runtime, project and test task, and they are level on design. The gap sits in three places.

| Category | Sonnet 5.5 | GLM 5.3 Flash |
|---|---|---|
| Frameworks (96) | 95 | 92 |
| Ops (28) | 28 | 27 |
| End to end (5) | 4 | 3 |
| Design (8, scored of 800) | 721 | 725 |
| Interaction (27), visual (9), runtime (5), project (4), tests (3), build (1) | all | all |

The end-to-end jobs are the hardest in the suite: each asks for a small feature end to end, from data model to screens to tests, and grades it with hidden unit and UI tests. Sonnet missed one of five and GLM two. In the frameworks, GLM missed a StoreKit task and three of the iOS 27 SDK tasks (data detection, Foundation Models and WebKit), and in ops a simulator status report. Sonnet's other miss is a Core Data merge policy that does not compile in Swift 6 mode.

## Cost

GLM 5.3 Flash costs about 69% of what Sonnet does for the suite, and reaches about 97% of Sonnet's passes.

![AppleBench score against total list-price cost]({{ '/assets/img/blog/score-vs-cost.svg' | relative_url }})

On the 148 tasks this post first covered, GLM cost 38% of Sonnet. The gap has narrowed because GLM spends much longer on the harder work the suite has added since. On the 178 code tasks GLM still costs half as much ($8.60 against $17.62), but on the eight design tasks it spent $4.80 to Sonnet's $1.73 for the same score.

The bill is not driven by how much the models write. GLM produced 1.5M output tokens and Sonnet 0.6M. The difference is in what each pays to read. Sonnet served almost all of its 36M prompt tokens from Anthropic's cache, which is billed at a fraction of the input price. GLM read 355M prompt tokens, 17M of them uncached, and still came out cheaper because its per-token price is so much lower.

## Time

The catch is time. GLM takes more than two and a half times as long on a typical task, and on its slowest tasks the gap widens: one task in ten took GLM over seventeen minutes. Across the suite, Sonnet's runs took about eight hours and GLM's about twenty-three.

![Active time per percentage point: Sonnet 5.5 2.6 minutes, GLM 5.3 Flash 12.6 minutes]({{ '/assets/img/blog/time-per-point.svg' | relative_url }})

## Which one to use

If you sit and wait for the agent, pick Sonnet: it finishes most fixes in a minute or two, and on the hardest feature work it is a little more reliable. If the agent runs unattended, in CI or in bulk, GLM gets almost the same work done for about two thirds of the price, and the extra minutes cost you nothing.

## How to read these numbers

- Costs are at each model's list price per token, the same way for every model, not what a particular plan or gateway bills.
- Effort is each provider's documented default, not the maximum. Higher effort would raise both scores and both bills.
- A single run per task. A five-task gap is close to what a second run can move, so treat the two as close on capability and far apart on speed.

Per-task results for both models, with every grader's verdict, are on the [Results page]({{ '/benchmarks/' | relative_url }}).
