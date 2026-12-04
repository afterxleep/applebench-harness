---
title: "Amazon Ergo 1.0 vs GLM 5.3 Flash and the small models"
date: 2026-12-04
lede: "Amazon Ergo 1.0 scored 92.2%, 7th of 11: level with the leaders on single tasks, behind GLM 5.3 Flash on end-to-end jobs, clear of the small models, and the most expensive and slowest of the group to run."
---

> **Run details**<br>
> Suite: AppleBench Gold Suite 1.3 (released 28 November 2026)<br>
> Tasks: 178, including 5 end-to-end jobs and 30 iOS 27 SDK framework tasks added in 1.3<br>
> Scoring: 1 point per task, 4 points per end-to-end job<br>
> Effort: each model's default or provider-suggested setting<br>
> Results as of: 4 December 2026
>
> Scores in this post apply to Gold Suite 1.3 only. Future suite versions add and change tasks, so numbers from different versions aren't directly comparable.

Amazon Ergo 1.0 scored 92.2% on Gold Suite 1.3. That puts it 7th of the 11 runs, behind GLM 5.3 Flash and ahead of Haiku 5.5 and GPT-6 Luna.

Every task is a broken Xcode project. A task passes only when the project builds, the tests pass and the app runs in the simulator.

End-to-end jobs are complete product workflows across several frameworks, not single fixes. Each one gets four times the time budget of a standard task, so it's worth 4 points. Missing one costs a single task of pass rate but 4 points of score.

<figure class="post-figure">
<svg class="post-chart" viewBox="0 0 640 240" width="100%" role="img" aria-labelledby="c1t c1d" style="max-width:640px;display:block;font:13px -apple-system,BlinkMacSystemFont,sans-serif">
<title id="c1t">AppleBench score</title>
<desc id="c1d">Sonnet 5.5 97.4%; GPT-6.1 Terra 95.3%; GLM 5.3 Flash 93.3%; Amazon Ergo 1.0 92.2%; Haiku 5.5 86.0%; GPT-6 Luna 71.0%</desc>
<line x1="150.0" y1="8" x2="150.0" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="150.0" y="232" text-anchor="middle" style="fill:var(--ink-3)">0%</text>
<line x1="258.5" y1="8" x2="258.5" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="258.5" y="232" text-anchor="middle" style="fill:var(--ink-3)">25%</text>
<line x1="367.0" y1="8" x2="367.0" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="367.0" y="232" text-anchor="middle" style="fill:var(--ink-3)">50%</text>
<line x1="475.5" y1="8" x2="475.5" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="475.5" y="232" text-anchor="middle" style="fill:var(--ink-3)">75%</text>
<line x1="584.0" y1="8" x2="584.0" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="584.0" y="232" text-anchor="middle" style="fill:var(--ink-3)">100%</text>
<text x="140" y="23.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Sonnet 5.5</text>
<rect x="150" y="8" width="422.7" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="578.7" y="23.5" style="fill:var(--ink);font-weight:400">97.4%</text>
<text x="140" y="57.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6.1 Terra</text>
<rect x="150" y="42" width="413.6" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="569.6" y="57.5" style="fill:var(--ink);font-weight:400">95.3%</text>
<text x="140" y="91.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GLM 5.3 Flash</text>
<rect x="150" y="76" width="404.9" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="560.9" y="91.5" style="fill:var(--ink);font-weight:400">93.3%</text>
<text x="140" y="125.5" text-anchor="end" style="fill:var(--ink);font-weight:600">Amazon Ergo 1.0</text>
<rect x="150" y="110" width="400.1" height="22" rx="3" style="fill:var(--series-1)"/>
<text x="556.1" y="125.5" style="fill:var(--ink);font-weight:600">92.2%</text>
<text x="140" y="159.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Haiku 5.5</text>
<rect x="150" y="144" width="373.2" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="529.2" y="159.5" style="fill:var(--ink);font-weight:400">86.0%</text>
<text x="140" y="193.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6 Luna</text>
<rect x="150" y="178" width="308.1" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="464.1" y="193.5" style="fill:var(--ink);font-weight:400">71.0%</text>
</svg>
<figcaption>AppleBench score, Gold Suite 1.3.</figcaption>
</figure>

## Results

| Model | Effort | Score | Raw pass | End-to-end |
|---|---|---|---|---|
| Sonnet 5.5 | High | 97.4% | 176/178 (98.9%) | 4/5 |
| GPT-6.1 Terra | Medium | 95.3% | 172/178 (96.6%) | 4/5 |
| GLM 5.3 Flash | Max | 93.3% | 171/178 (96.1%) | 3/5 |
| Amazon Ergo 1.0 | Default | 92.2% | 172/178 (96.6%) | 2/5 |
| Haiku 5.5 | Medium | 86.0% | 163/178 (91.6%) | 1/5 |
| GPT-6 Luna | Medium | 71.0% | 137/178 (77.0%) | 0/5 |

## Single tasks vs end-to-end

Ergo's raw pass rate is 96.6%, the same as GPT-6.1 Terra and above GLM 5.3 Flash at 96.1%. The difference is in the end-to-end jobs. Ergo completed 2 of 5, GLM completed 3, and Terra and Sonnet 5.5 completed 4 each. That's why Ergo ranks below GLM even though it passed one more task overall.

<figure class="post-figure">
<svg class="post-chart" viewBox="0 0 640 346" width="100%" role="img" aria-labelledby="c2t c2d" style="max-width:640px;display:block;font:13px -apple-system,BlinkMacSystemFont,sans-serif">
<title id="c2t">Raw pass rate and end-to-end jobs completed</title>
<desc id="c2d">Sonnet 5.5: raw pass 98.9%, end-to-end 80%; GPT-6.1 Terra: raw pass 96.6%, end-to-end 80%; GLM 5.3 Flash: raw pass 96.1%, end-to-end 60%; Amazon Ergo 1.0: raw pass 96.6%, end-to-end 40%; Haiku 5.5: raw pass 91.6%, end-to-end 20%; GPT-6 Luna: raw pass 77.0%, end-to-end 0%</desc>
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
<text x="503.2" y="71" style="fill:var(--ink-2);font-size:12px">80% (4/5)</text>
<text x="140" y="108.5" text-anchor="end" style="fill:var(--ink);font-weight:600">GPT-6.1 Terra</text>
<rect x="150" y="88" width="419.2" height="14" rx="2" style="fill:var(--series-1)"/>
<text x="575.2" y="99" style="fill:var(--ink-2);font-size:12px">96.6%</text>
<rect x="150" y="106" width="347.2" height="14" rx="2" style="fill:var(--series-5)"/>
<text x="503.2" y="117" style="fill:var(--ink-2);font-size:12px">80% (4/5)</text>
<text x="140" y="154.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GLM 5.3 Flash</text>
<rect x="150" y="134" width="417.1" height="14" rx="2" style="fill:var(--line-strong)"/>
<text x="573.1" y="145" style="fill:var(--ink-2);font-size:12px">96.1%</text>
<rect x="150" y="152" width="260.4" height="14" rx="2" style="fill:var(--line)"/>
<text x="416.4" y="163" style="fill:var(--ink-2);font-size:12px">60% (3/5)</text>
<text x="140" y="200.5" text-anchor="end" style="fill:var(--ink);font-weight:600">Amazon Ergo 1.0</text>
<rect x="150" y="180" width="419.2" height="14" rx="2" style="fill:var(--series-1)"/>
<text x="575.2" y="191" style="fill:var(--ink-2);font-size:12px">96.6%</text>
<rect x="150" y="198" width="173.6" height="14" rx="2" style="fill:var(--series-5)"/>
<text x="329.6" y="209" style="fill:var(--ink-2);font-size:12px">40% (2/5)</text>
<text x="140" y="246.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Haiku 5.5</text>
<rect x="150" y="226" width="397.5" height="14" rx="2" style="fill:var(--line-strong)"/>
<text x="553.5" y="237" style="fill:var(--ink-2);font-size:12px">91.6%</text>
<rect x="150" y="244" width="86.8" height="14" rx="2" style="fill:var(--line)"/>
<text x="242.8" y="255" style="fill:var(--ink-2);font-size:12px">20% (1/5)</text>
<text x="140" y="292.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6 Luna</text>
<rect x="150" y="272" width="334.2" height="14" rx="2" style="fill:var(--line-strong)"/>
<text x="490.2" y="283" style="fill:var(--ink-2);font-size:12px">77.0%</text>
<text x="156.0" y="301" style="fill:var(--ink-2);font-size:12px">0% (0/5)</text>
</svg>
<figcaption>Raw pass rate and end-to-end jobs completed, Gold Suite 1.3.</figcaption>
</figure>

## Against the open-weight field

GLM 5.3 Flash is the older model, and it's still the strongest open-weight result on AppleBench at 93.3%, 1.1 points ahead of Ergo. Both models pass almost all of the single tasks. GLM completed one more end-to-end job.

## Against the small models

Ergo is clearly ahead of the small tier. It scored 6.2 points above Haiku 5.5 and 21.2 points above GPT-6 Luna. Haiku completed 1 end-to-end job and Luna completed none.

## Cost and speed

Ergo is also the most expensive model in this group to run, and the slowest. At list price the full suite cost $22.57, about $0.13 a task: 2.6 times GLM 5.3 Flash ($8.60) for a lower score, 3.7 times GPT-6.1 Terra ($6.13), and more than Sonnet 5.5 ($17.62), which scored 5.2 points higher. Haiku 5.5 and GPT-6 Luna cost $1.36 and $0.59.

It is also the slowest. Ergo took 5.0 minutes on a typical task (the median), against 4.5 for GLM, 1.7 for Sonnet and 1.6 for Terra, and 21.6 hours for the whole suite against 7.4 for Sonnet. Part of Ergo's run shared the machine with other runs, which adds some time, but not enough to change the order.

<figure class="post-figure">
<svg class="post-chart" viewBox="0 0 640 240" width="100%" role="img" aria-labelledby="c3t c3d" style="max-width:640px;display:block;font:13px -apple-system,BlinkMacSystemFont,sans-serif">
<title id="c3t">Cost of the full suite at list price</title>
<desc id="c3d">Amazon Ergo 1.0 $22.57; Sonnet 5.5 $17.62; GLM 5.3 Flash $8.60; GPT-6.1 Terra $6.13; Haiku 5.5 $1.36; GPT-6 Luna $0.59</desc>
<line x1="150.0" y1="8" x2="150.0" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="150.0" y="232" text-anchor="middle" style="fill:var(--ink-3)">$0</text>
<line x1="234.0" y1="8" x2="234.0" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="234.0" y="232" text-anchor="middle" style="fill:var(--ink-3)">$5</text>
<line x1="318.0" y1="8" x2="318.0" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="318.0" y="232" text-anchor="middle" style="fill:var(--ink-3)">$10</text>
<line x1="402.0" y1="8" x2="402.0" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="402.0" y="232" text-anchor="middle" style="fill:var(--ink-3)">$15</text>
<line x1="486.0" y1="8" x2="486.0" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="486.0" y="232" text-anchor="middle" style="fill:var(--ink-3)">$20</text>
<line x1="570.0" y1="8" x2="570.0" y2="216" style="stroke:var(--line);stroke-width:1"/>
<text x="570.0" y="232" text-anchor="middle" style="fill:var(--ink-3)">$25</text>
<text x="140" y="23.5" text-anchor="end" style="fill:var(--ink);font-weight:600">Amazon Ergo 1.0</text>
<rect x="150" y="8" width="379.2" height="22" rx="3" style="fill:var(--series-1)"/>
<text x="535.2" y="23.5" style="fill:var(--ink);font-weight:600">$22.57</text>
<text x="140" y="57.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Sonnet 5.5</text>
<rect x="150" y="42" width="296.0" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="452.0" y="57.5" style="fill:var(--ink);font-weight:400">$17.62</text>
<text x="140" y="91.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GLM 5.3 Flash</text>
<rect x="150" y="76" width="144.5" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="300.5" y="91.5" style="fill:var(--ink);font-weight:400">$8.60</text>
<text x="140" y="125.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6.1 Terra</text>
<rect x="150" y="110" width="103.0" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="259.0" y="125.5" style="fill:var(--ink);font-weight:400">$6.13</text>
<text x="140" y="159.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Haiku 5.5</text>
<rect x="150" y="144" width="22.8" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="178.8" y="159.5" style="fill:var(--ink);font-weight:400">$1.36</text>
<text x="140" y="193.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6 Luna</text>
<rect x="150" y="178" width="9.9" height="22" rx="3" style="fill:var(--line-strong)"/>
<text x="165.9" y="193.5" style="fill:var(--ink);font-weight:400">$0.59</text>
</svg>
<figcaption>Cost of all 178 tasks at list price, Gold Suite 1.3.</figcaption>
</figure>

Full results and per-model runs are at [applebench.dev/benchmarks]({{ '/benchmarks/' | relative_url }}).
