---
title: "Amazon Ergo 1.0 vs GLM 5.3 Flash and the small models"
date: 2026-12-04
lede: "Amazon Ergo 1.0 scored 90.8%, 7th of 10: level with the leaders on single tasks, behind GLM 5.3 Flash on end-to-end jobs, clear of the small models, and, with no image input, the most expensive model of the group on the design-to-code tasks."
---

> **Correction, 14 December 2026.** The costs below left out reasoning tokens, which providers bill at the output rate, and the higher rates some providers charge for very long requests. Every model has been repriced from its recorded requests; no score changed. Corrected: Ergo's suite cost $57.95 (not $47.97), about $0.31 a task. Its eight design-to-code tasks cost $27.41, now less than its other 178 tasks together ($30.54): $3.43 a design task against $0.17 for an ordinary one, 20 times as much. Ergo costs 3.8 times GLM 5.3 Flash ($15.32), 8.8 times GPT-6.1 Terra ($6.55) and 2.7 times Sonnet 5.5 ($21.71); only Gemini 4 Hydrogen ($65.72) and Grok 4.7 ($247.24) cost more, and MiniMax M3 ($52.83) now costs less. Haiku 5.5 cost $2.23 and GPT-6 Luna $0.67. On the design tasks GLM spent $5.36, GPT-6.2 Sol $2.77, Sonnet $2.08, Haiku $0.38 and Terra $0.35.

> **Run details**<br>
> Suite: AppleBench Gold Suite 1.4 (released 7 December 2026)<br>
> Tasks: 186, including 5 end-to-end jobs, 30 iOS 27 SDK framework tasks and 8 design-to-code tasks<br>
> Scoring: 100 points a task, 500 an end-to-end job; a design-to-code task earns its likeness score, 0 to 100<br>
> Effort: each model's default or provider-suggested setting (Ergo has a single setting)<br>
> Cost: model-owner list price, including cached input<br>
> Results as of: 7 December 2026
>
> This post was first written on Gold Suite 1.3 (178 tasks) and has been updated to Gold Suite 1.4. Numbers from different suite versions aren't directly comparable.

Amazon Ergo 1.0 scored 90.8% on Gold Suite 1.4. That puts it 7th of the 10 models, behind GLM 5.3 Flash and ahead of Haiku 5.5, MiniMax M3 and GPT-6 Luna.

Every task is a broken Xcode project or a screen to build. A task passes only when the project builds, the tests pass and the app runs in the simulator. A design-to-code task hands the model a picture of one iPhone screen; the running app is scored from 0 to 100 on how closely it matches.

End-to-end jobs are complete product workflows across several frameworks, not single fixes. Each one gets four times the time budget of a standard task and is worth 500 points instead of 100. Missing one costs a single task of pass rate but five tasks' worth of score.

<figure class="post-figure">
<svg class="post-chart" viewBox="0 0 640 278" width="100%" role="img" aria-labelledby="c1t c1d" style="max-width:640px;display:block;font:13px -apple-system,BlinkMacSystemFont,sans-serif">
<title id="c1t">AppleBench score</title>
<desc id="c1d">Sonnet 5.5 96.7%; GPT-6.1 Terra 94.8%; GLM 5.3 Flash 92.4%; Amazon Ergo 1.0 90.8%; Haiku 5.5 84.5%; MiniMax M3 74.0%; GPT-6 Luna 68.8%</desc>
<line x1="150.0" y1="8" x2="150.0" y2="246" style="stroke:var(--line);stroke-width:1"/>
<text x="150.0" y="262" text-anchor="middle" style="fill:var(--ink-3)">0%</text>
<line x1="255.0" y1="8" x2="255.0" y2="246" style="stroke:var(--line);stroke-width:1"/>
<text x="255.0" y="262" text-anchor="middle" style="fill:var(--ink-3)">25%</text>
<line x1="360.0" y1="8" x2="360.0" y2="246" style="stroke:var(--line);stroke-width:1"/>
<text x="360.0" y="262" text-anchor="middle" style="fill:var(--ink-3)">50%</text>
<line x1="465.0" y1="8" x2="465.0" y2="246" style="stroke:var(--line);stroke-width:1"/>
<text x="465.0" y="262" text-anchor="middle" style="fill:var(--ink-3)">75%</text>
<line x1="570.0" y1="8" x2="570.0" y2="246" style="stroke:var(--line);stroke-width:1"/>
<text x="570.0" y="262" text-anchor="middle" style="fill:var(--ink-3)">100%</text>
<text x="140" y="23.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Sonnet 5.5</text>
<rect x="150" y="8" width="406.1" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="562.1" y="23.5" style="fill:var(--ink);font-weight:400">96.7%</text>
<text x="140" y="57.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6.1 Terra</text>
<rect x="150" y="42" width="398.2" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="554.2" y="57.5" style="fill:var(--ink);font-weight:400">94.8%</text>
<text x="140" y="91.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GLM 5.3 Flash</text>
<rect x="150" y="76" width="388.1" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="544.1" y="91.5" style="fill:var(--ink);font-weight:400">92.4%</text>
<text x="140" y="125.5" text-anchor="end" style="fill:var(--ink);font-weight:600">Amazon Ergo 1.0</text>
<rect x="150" y="110" width="381.4" height="22" rx="3" style="fill:var(--series-1)"/>
<text x="537.4" y="125.5" style="fill:var(--ink);font-weight:600">90.8%</text>
<text x="140" y="159.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Haiku 5.5</text>
<rect x="150" y="144" width="354.9" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="510.9" y="159.5" style="fill:var(--ink);font-weight:400">84.5%</text>
<text x="140" y="193.5" text-anchor="end" style="fill:var(--ink);font-weight:400">MiniMax M3</text>
<rect x="150" y="178" width="310.8" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="466.8" y="193.5" style="fill:var(--ink);font-weight:400">74.0%</text>
<text x="140" y="227.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6 Luna</text>
<rect x="150" y="212" width="289.0" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="445.0" y="227.5" style="fill:var(--ink);font-weight:400">68.8%</text>
</svg>
<figcaption>AppleBench score, Gold Suite 1.4.</figcaption>
</figure>

## Results

| Model | Effort | Score | Raw pass | End-to-end | Design to code (of 800) |
|---|---|---|---|---|---|
| Sonnet 5.5 | High | 96.7% | 184/186 (98.9%) | 4/5 | 721 |
| GPT-6.1 Terra | Medium | 94.8% | 180/186 (96.8%) | 4/5 | 722 |
| GLM 5.3 Flash | Max | 92.4% | 179/186 (96.2%) | 3/5 | 725 |
| Amazon Ergo 1.0 | Default | 90.8% | 180/186 (96.8%) | 2/5 | 712 |
| Haiku 5.5 | Medium | 84.5% | 171/186 (91.9%) | 1/5 | 714 |
| GPT-6 Luna | Medium | 68.8% | 145/186 (78.0%) | 0/5 | 465 |

## Single tasks vs end-to-end

Ergo's raw pass rate is 96.8%, the same as GPT-6.1 Terra and above GLM 5.3 Flash at 96.2%. The difference is in the end-to-end jobs. Ergo completed 2 of 5, GLM completed 3, and Terra and Sonnet 5.5 completed 4 each. That's why Ergo ranks below GLM even though it passed one more task overall.

<figure class="post-figure">
<svg class="post-chart" viewBox="0 0 640 346" width="100%" role="img" aria-labelledby="c2t c2d" style="max-width:640px;display:block;font:13px -apple-system,BlinkMacSystemFont,sans-serif">
<title id="c2t">Raw pass rate and end-to-end jobs completed</title>
<desc id="c2d">Sonnet 5.5: raw pass 98.9%, end-to-end 80%; GPT-6.1 Terra: raw pass 96.8%, end-to-end 80%; GLM 5.3 Flash: raw pass 96.2%, end-to-end 60%; Amazon Ergo 1.0: raw pass 96.8%, end-to-end 40%; Haiku 5.5: raw pass 91.9%, end-to-end 20%; GPT-6 Luna: raw pass 78.0%, end-to-end 0%</desc>
<rect x="150" y="12" width="12" height="12" rx="2" style="fill:var(--series-1)"/><text x="168" y="22.5" style="fill:var(--ink-2)">Raw pass rate</text>
<rect x="280" y="12" width="12" height="12" rx="2" style="fill:var(--series-5)"/><text x="298" y="22.5" style="fill:var(--ink-2)">End-to-end jobs completed</text>
<text x="490" y="22.5" style="fill:var(--ink-3)">Other models in grey</text>
<line x1="150.0" y1="36" x2="150.0" y2="322" style="stroke:var(--line);stroke-width:1"/>
<text x="150.0" y="338" text-anchor="middle" style="fill:var(--ink-3)">0%</text>
<line x1="258.5" y1="36" x2="258.5" y2="322" style="stroke:var(--line);stroke-width:1"/>
<text x="258.5" y="338" text-anchor="middle" style="fill:var(--ink-3)">25%</text>
<line x1="367.0" y1="36" x2="367.0" y2="322" style="stroke:var(--line);stroke-width:1"/>
<text x="367.0" y="338" text-anchor="middle" style="fill:var(--ink-3)">50%</text>
<line x1="475.5" y1="36" x2="475.5" y2="322" style="stroke:var(--line);stroke-width:1"/>
<text x="475.5" y="338" text-anchor="middle" style="fill:var(--ink-3)">75%</text>
<line x1="584.0" y1="36" x2="584.0" y2="322" style="stroke:var(--line);stroke-width:1"/>
<text x="584.0" y="338" text-anchor="middle" style="fill:var(--ink-3)">100%</text>
<text x="140" y="62.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Sonnet 5.5</text>
<rect x="150" y="42" width="429.2" height="14" rx="2" style="fill:var(--line-strong)"/>
<text x="585.2" y="53" style="fill:var(--ink-2);font-size:12px">98.9%</text>
<rect x="150" y="60" width="347.2" height="14" rx="2" style="fill:var(--line)"/>
<text x="503.2" y="71" style="fill:var(--ink-2);font-size:12px">4/5</text>
<text x="140" y="108.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6.1 Terra</text>
<rect x="150" y="88" width="420.1" height="14" rx="2" style="fill:var(--line-strong)"/>
<text x="576.1" y="99" style="fill:var(--ink-2);font-size:12px">96.8%</text>
<rect x="150" y="106" width="347.2" height="14" rx="2" style="fill:var(--line)"/>
<text x="503.2" y="117" style="fill:var(--ink-2);font-size:12px">4/5</text>
<text x="140" y="154.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GLM 5.3 Flash</text>
<rect x="150" y="134" width="417.5" height="14" rx="2" style="fill:var(--line-strong)"/>
<text x="573.5" y="145" style="fill:var(--ink-2);font-size:12px">96.2%</text>
<rect x="150" y="152" width="260.4" height="14" rx="2" style="fill:var(--line)"/>
<text x="416.4" y="163" style="fill:var(--ink-2);font-size:12px">3/5</text>
<text x="140" y="200.5" text-anchor="end" style="fill:var(--ink);font-weight:600">Amazon Ergo 1.0</text>
<rect x="150" y="180" width="420.1" height="14" rx="2" style="fill:var(--series-1)"/>
<text x="576.1" y="191" style="fill:var(--ink-2);font-size:12px">96.8%</text>
<rect x="150" y="198" width="173.6" height="14" rx="2" style="fill:var(--series-5)"/>
<text x="329.6" y="209" style="fill:var(--ink-2);font-size:12px">2/5</text>
<text x="140" y="246.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Haiku 5.5</text>
<rect x="150" y="226" width="398.8" height="14" rx="2" style="fill:var(--line-strong)"/>
<text x="554.8" y="237" style="fill:var(--ink-2);font-size:12px">91.9%</text>
<rect x="150" y="244" width="86.8" height="14" rx="2" style="fill:var(--line)"/>
<text x="242.8" y="255" style="fill:var(--ink-2);font-size:12px">1/5</text>
<text x="140" y="292.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6 Luna</text>
<rect x="150" y="272" width="338.5" height="14" rx="2" style="fill:var(--line-strong)"/>
<text x="494.5" y="283" style="fill:var(--ink-2);font-size:12px">78.0%</text>
<rect x="150" y="290" width="2.0" height="14" rx="2" style="fill:var(--line)"/>
<text x="158.0" y="301" style="fill:var(--ink-2);font-size:12px">0/5</text>
</svg>
<figcaption>Raw pass rate and end-to-end jobs completed, Gold Suite 1.4.</figcaption>
</figure>

## Against the open-weight field

GLM 5.3 Flash is the older model, and it's still the strongest open-weight result on AppleBench at 92.4%, 1.6 points ahead of Ergo. Both models pass almost all of the single tasks and score almost the same on design to code (725 and 712). GLM completed one more end-to-end job.

## Against the small models

Ergo is clearly ahead of the small tier. It scored 6.3 points above Haiku 5.5 and 22.0 points above GPT-6 Luna. Haiku completed 1 end-to-end job and Luna completed none.

## Design to code without seeing the design

Ergo scored 712 of 800 on the eight design-to-code tasks: 100, 100, 99, 100 and 98 on the five everyday screens, and 60, 83 and 72 on the three dense ones. That is level with GLM 5.3 Flash (725), GPT-6.1 Terra (722) and Sonnet 5.5 (721).

The cost is another story. Those eight tasks cost $25.40 at list price, more than the other 178 tasks together ($22.57). That is $3.18 a design-to-code task against $0.13 for an ordinary one, 25 times as much.

<figure class="post-figure">
<svg class="post-chart" viewBox="0 0 640 244" width="100%" role="img" aria-labelledby="c4t c4d" style="max-width:640px;display:block;font:13px -apple-system,BlinkMacSystemFont,sans-serif">
<title id="c4t">Cost of the eight design-to-code tasks at list price</title>
<desc id="c4d">Amazon Ergo 1.0 $25.40; GLM 5.3 Flash $4.80; GPT-6.2 Sol $2.55; Sonnet 5.5 $1.73; GPT-6.1 Terra $0.34; Haiku 5.5 $0.21</desc>
<line x1="150.0" y1="8" x2="150.0" y2="212" style="stroke:var(--line);stroke-width:1"/>
<text x="150.0" y="228" text-anchor="middle" style="fill:var(--ink-3)">$0</text>
<line x1="234.0" y1="8" x2="234.0" y2="212" style="stroke:var(--line);stroke-width:1"/>
<text x="234.0" y="228" text-anchor="middle" style="fill:var(--ink-3)">$5</text>
<line x1="318.0" y1="8" x2="318.0" y2="212" style="stroke:var(--line);stroke-width:1"/>
<text x="318.0" y="228" text-anchor="middle" style="fill:var(--ink-3)">$10</text>
<line x1="402.0" y1="8" x2="402.0" y2="212" style="stroke:var(--line);stroke-width:1"/>
<text x="402.0" y="228" text-anchor="middle" style="fill:var(--ink-3)">$15</text>
<line x1="486.0" y1="8" x2="486.0" y2="212" style="stroke:var(--line);stroke-width:1"/>
<text x="486.0" y="228" text-anchor="middle" style="fill:var(--ink-3)">$20</text>
<line x1="570.0" y1="8" x2="570.0" y2="212" style="stroke:var(--line);stroke-width:1"/>
<text x="570.0" y="228" text-anchor="middle" style="fill:var(--ink-3)">$25</text>
<text x="140" y="23.5" text-anchor="end" style="fill:var(--ink);font-weight:600">Amazon Ergo 1.0</text>
<rect x="150" y="8" width="426.7" height="22" rx="3" style="fill:var(--series-1)"/>
<text x="582.7" y="23.5" style="fill:var(--ink);font-weight:600">$25.40</text>
<text x="140" y="57.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GLM 5.3 Flash</text>
<rect x="150" y="42" width="80.6" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="236.6" y="57.5" style="fill:var(--ink);font-weight:400">$4.80</text>
<text x="140" y="91.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6.2 Sol</text>
<rect x="150" y="76" width="42.8" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="198.8" y="91.5" style="fill:var(--ink);font-weight:400">$2.55</text>
<text x="140" y="125.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Sonnet 5.5</text>
<rect x="150" y="110" width="29.1" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="185.1" y="125.5" style="fill:var(--ink);font-weight:400">$1.73</text>
<text x="140" y="159.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6.1 Terra</text>
<rect x="150" y="144" width="5.7" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="161.7" y="159.5" style="fill:var(--ink);font-weight:400">$0.34</text>
<text x="140" y="193.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Haiku 5.5</text>
<rect x="150" y="178" width="3.5" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="159.5" y="193.5" style="fill:var(--ink);font-weight:400">$0.21</text>
</svg>
<figcaption>Cost of the eight design-to-code tasks at list price. Scores of 800: Ergo 712, GLM 725, Sol 788, Sonnet 721, Terra 722, Haiku 714.</figcaption>
</figure>

The reason is that Ergo takes no image input. It can't look at the picture, and it can't look at its own app either. The other models here take image input, so they can look at the design and at a screenshot of what they built. Ergo has to measure instead. It writes scripts that run text recognition over the picture to find every label and where it sits, samples pixels to recover colors, and crops regions to work out sizes and spacing. Then it builds the screen, captures it, runs the same measurements on its own capture and compares the numbers, over and over until they agree.

That works, which is the interesting part: a model that never saw the design reproduced five of the eight screens almost exactly. But it takes a very long conversation, and a long conversation is what costs money. Every turn re-reads everything that came before it. On an ordinary task Ergo re-read 1.2 million cached tokens; on a design-to-code task it re-read 69 million, 58 times as much, and wrote 203,000 tokens of output against 9,000. About two thirds of the cost of each design-to-code task is that re-reading, at $0.03 per million tokens.

The dense screens show the limit of the approach. With more elements to locate there is more to measure and more to get wrong, so they took longer (40 to 52 minutes each), cost more ($3.70, $6.20 and $7.21) and scored lower. Measuring finds where things are; it is much worse at judging whether a busy screen looks right.

## Cost and speed

With the design-to-code tasks counted, Ergo is one of the most expensive models on the suite. At list price the full suite cost $47.97, about $0.26 a task: 3.6 times GLM 5.3 Flash ($13.40) for a lower score, 7.4 times GPT-6.1 Terra ($6.47), and 2.5 times Sonnet 5.5 ($19.35), which scored 5.9 points higher. Only Gemini 4 Hydrogen ($52.79) and MiniMax M3 ($50.92) cost more. Haiku 5.5 and GPT-6 Luna cost $1.57 and $0.65.

<figure class="post-figure">
<svg class="post-chart" viewBox="0 0 640 312" width="100%" role="img" aria-labelledby="c3t c3d" style="max-width:640px;display:block;font:13px -apple-system,BlinkMacSystemFont,sans-serif">
<title id="c3t">Cost of the full suite at list price</title>
<desc id="c3d">Gemini 4 Hydrogen $52.79; MiniMax M3 $50.92; Amazon Ergo 1.0 $47.97; Sonnet 5.5 $19.35; GLM 5.3 Flash $13.40; GPT-6.1 Terra $6.47; Haiku 5.5 $1.57; GPT-6 Luna $0.65</desc>
<line x1="150.0" y1="8" x2="150.0" y2="280" style="stroke:var(--line);stroke-width:1"/>
<text x="150.0" y="296" text-anchor="middle" style="fill:var(--ink-3)">$0</text>
<line x1="226.4" y1="8" x2="226.4" y2="280" style="stroke:var(--line);stroke-width:1"/>
<text x="226.4" y="296" text-anchor="middle" style="fill:var(--ink-3)">$10</text>
<line x1="302.7" y1="8" x2="302.7" y2="280" style="stroke:var(--line);stroke-width:1"/>
<text x="302.7" y="296" text-anchor="middle" style="fill:var(--ink-3)">$20</text>
<line x1="379.1" y1="8" x2="379.1" y2="280" style="stroke:var(--line);stroke-width:1"/>
<text x="379.1" y="296" text-anchor="middle" style="fill:var(--ink-3)">$30</text>
<line x1="455.5" y1="8" x2="455.5" y2="280" style="stroke:var(--line);stroke-width:1"/>
<text x="455.5" y="296" text-anchor="middle" style="fill:var(--ink-3)">$40</text>
<line x1="531.8" y1="8" x2="531.8" y2="280" style="stroke:var(--line);stroke-width:1"/>
<text x="531.8" y="296" text-anchor="middle" style="fill:var(--ink-3)">$50</text>
<text x="140" y="23.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Gemini 4 Hydrogen</text>
<rect x="150" y="8" width="403.1" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="559.1" y="23.5" style="fill:var(--ink);font-weight:400">$52.79</text>
<text x="140" y="57.5" text-anchor="end" style="fill:var(--ink);font-weight:400">MiniMax M3</text>
<rect x="150" y="42" width="388.8" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="544.8" y="57.5" style="fill:var(--ink);font-weight:400">$50.92</text>
<text x="140" y="91.5" text-anchor="end" style="fill:var(--ink);font-weight:600">Amazon Ergo 1.0</text>
<rect x="150" y="76" width="366.3" height="22" rx="3" style="fill:var(--series-1)"/>
<text x="522.3" y="91.5" style="fill:var(--ink);font-weight:600">$47.97</text>
<text x="140" y="125.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Sonnet 5.5</text>
<rect x="150" y="110" width="147.8" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="303.8" y="125.5" style="fill:var(--ink);font-weight:400">$19.35</text>
<text x="140" y="159.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GLM 5.3 Flash</text>
<rect x="150" y="144" width="102.3" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="258.3" y="159.5" style="fill:var(--ink);font-weight:400">$13.40</text>
<text x="140" y="193.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6.1 Terra</text>
<rect x="150" y="178" width="49.4" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="205.4" y="193.5" style="fill:var(--ink);font-weight:400">$6.47</text>
<text x="140" y="227.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Haiku 5.5</text>
<rect x="150" y="212" width="12.0" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="168.0" y="227.5" style="fill:var(--ink);font-weight:400">$1.57</text>
<text x="140" y="261.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6 Luna</text>
<rect x="150" y="246" width="5.0" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="161.0" y="261.5" style="fill:var(--ink);font-weight:400">$0.65</text>
</svg>
<figcaption>Cost of all 186 tasks at list price, Gold Suite 1.4.</figcaption>
</figure>

It is also the slowest. Ergo took 5.1 minutes on a typical task (the median), against 4.8 for GLM, 1.8 for Sonnet and 1.6 for Terra, and 26.9 hours for the whole suite against 7.9 for Sonnet. Part of Ergo's run shared the machine with other runs, which adds some time, but not enough to change the order.

Five of the design-to-code tasks ran through OpenRouter and the three dense ones through Amazon Bedrock; every other task ran through OpenRouter. Costs are list price on both routes.

Full results and per-model runs are at [applebench.dev/benchmarks]({{ '/benchmarks/' | relative_url }}).
