---
title: "Gemini 4 Hydrogen: high score, highest bill"
date: 2026-12-03
lede: "Gemini 4 Hydrogen scored 97.4%, tied with Sonnet 5.5, and cost $50.70 for the suite, almost three times as much, because it reads its whole build log and pays for it on every turn."
---

> **Run details**<br>
> Suite: AppleBench Gold Suite 1.3 (released 28 November 2026)<br>
> Tasks: 178, including 5 end-to-end jobs<br>
> Scoring: 1 point per task, 4 points per end-to-end job<br>
> Effort: each model's default or provider-suggested setting (Gemini 4 Hydrogen: medium)<br>
> Cost: model-owner list price, including cached input<br>
> Results as of: 4 December 2026
>
> Scores in this post apply to Gold Suite 1.3 only. Future suite versions add and change tasks, so numbers from different versions aren't directly comparable.

Gemini 4 Hydrogen scored 97.4% on Gold Suite 1.3, tied with Sonnet 5.5 for third place at the time of writing. It's also the most expensive run so far: $50.70 for the full suite.

<figure class="post-figure">
<svg class="post-chart hs" viewBox="0 0 640 380" width="100%" role="img" aria-labelledby="h1t h1d" style="max-width:640px;display:block;font:13px -apple-system,BlinkMacSystemFont,sans-serif">
<title id="h1t">AppleBench score against suite cost</title>
<desc id="h1d">GPT-6.2 Sol: $15.34, 99.0%; Opus 5.5: $39.33, 98.4%; Sonnet 5.5: $17.62, 97.4%; Gemini 4 Hydrogen: $50.70, 97.4%; GPT-6.1 Terra: $6.13, 95.3%</desc>
<style>.hs .pt{cursor:default;transition:opacity .15s}.hs .pt circle{transition:r .15s}.hs:hover .pt{opacity:.3}.hs .pt:hover{opacity:1}.hs .pt:hover circle{r:10px}</style>
<line x1="56.0" y1="16" x2="56.0" y2="332" style="stroke:var(--line)"/><text x="56.0" y="350" text-anchor="middle" style="fill:var(--ink-3)">$0</text>
<line x1="149.3" y1="16" x2="149.3" y2="332" style="stroke:var(--line)"/><text x="149.3" y="350" text-anchor="middle" style="fill:var(--ink-3)">$10</text>
<line x1="242.7" y1="16" x2="242.7" y2="332" style="stroke:var(--line)"/><text x="242.7" y="350" text-anchor="middle" style="fill:var(--ink-3)">$20</text>
<line x1="336.0" y1="16" x2="336.0" y2="332" style="stroke:var(--line)"/><text x="336.0" y="350" text-anchor="middle" style="fill:var(--ink-3)">$30</text>
<line x1="429.3" y1="16" x2="429.3" y2="332" style="stroke:var(--line)"/><text x="429.3" y="350" text-anchor="middle" style="fill:var(--ink-3)">$40</text>
<line x1="522.7" y1="16" x2="522.7" y2="332" style="stroke:var(--line)"/><text x="522.7" y="350" text-anchor="middle" style="fill:var(--ink-3)">$50</text>
<line x1="616.0" y1="16" x2="616.0" y2="332" style="stroke:var(--line)"/><text x="616.0" y="350" text-anchor="middle" style="fill:var(--ink-3)">$60</text>
<line x1="56" y1="332.0" x2="616" y2="332.0" style="stroke:var(--line)"/><text x="48" y="336.0" text-anchor="end" style="fill:var(--ink-3)">94%</text>
<line x1="56" y1="279.3" x2="616" y2="279.3" style="stroke:var(--line)"/><text x="48" y="283.3" text-anchor="end" style="fill:var(--ink-3)">95%</text>
<line x1="56" y1="226.7" x2="616" y2="226.7" style="stroke:var(--line)"/><text x="48" y="230.7" text-anchor="end" style="fill:var(--ink-3)">96%</text>
<line x1="56" y1="174.0" x2="616" y2="174.0" style="stroke:var(--line)"/><text x="48" y="178.0" text-anchor="end" style="fill:var(--ink-3)">97%</text>
<line x1="56" y1="121.3" x2="616" y2="121.3" style="stroke:var(--line)"/><text x="48" y="125.3" text-anchor="end" style="fill:var(--ink-3)">98%</text>
<line x1="56" y1="68.7" x2="616" y2="68.7" style="stroke:var(--line)"/><text x="48" y="72.7" text-anchor="end" style="fill:var(--ink-3)">99%</text>
<line x1="56" y1="16.0" x2="616" y2="16.0" style="stroke:var(--line)"/><text x="48" y="20.0" text-anchor="end" style="fill:var(--ink-3)">100%</text>
<text x="336.0" y="374" text-anchor="middle" style="fill:var(--ink-2)">Suite cost at list price</text>
<text x="14" y="174.0" text-anchor="middle" transform="rotate(-90 14 174.0)" style="fill:var(--ink-2)">AppleBench score</text>
<line x1="230.5" y1="152.9" x2="519.2" y2="152.9" style="stroke:var(--ink-3);stroke-width:1.5;stroke-dasharray:4 4"/>
<text x="374.8" y="144.9" text-anchor="middle" style="fill:var(--ink-2);font-style:italic">Same score, 2.9× the cost</text>
<g class="pt"><title>GPT-6.2 Sol: 99.0% for $15.34</title><circle cx="199.2" cy="68.7" r="7" style="fill:var(--series-3);stroke:var(--bg,#fff);stroke-width:2"/><text x="209.2" y="62.7" text-anchor="start" style="fill:var(--series-3);font-weight:600">GPT-6.2 Sol</text><text x="209.2" y="77.7" text-anchor="start" style="fill:var(--series-3)">$15.34 · 99.0%</text></g>
<g class="pt"><title>Opus 5.5: 98.4% for $39.33</title><circle cx="423.1" cy="100.3" r="7" style="fill:var(--series-4);stroke:var(--bg,#fff);stroke-width:2"/><text x="433.1" y="94.3" text-anchor="start" style="fill:var(--series-4);font-weight:600">Opus 5.5</text><text x="433.1" y="109.3" text-anchor="start" style="fill:var(--series-4)">$39.33 · 98.4%</text></g>
<g class="pt"><title>Sonnet 5.5: 97.4% for $17.62</title><circle cx="220.5" cy="152.9" r="7" style="fill:var(--series-5);stroke:var(--bg,#fff);stroke-width:2"/><text x="224.5" y="174.9" text-anchor="start" style="fill:var(--series-5);font-weight:600">Sonnet 5.5</text><text x="224.5" y="189.9" text-anchor="start" style="fill:var(--series-5)">$17.62 · 97.4%</text></g>
<g class="pt"><title>Gemini 4 Hydrogen: 97.4% for $50.70</title><circle cx="529.2" cy="152.9" r="7" style="fill:var(--series-1);stroke:var(--bg,#fff);stroke-width:2"/><text x="529.2" y="174.9" text-anchor="end" style="fill:var(--series-1);font-weight:600">Gemini 4 Hydrogen</text><text x="529.2" y="189.9" text-anchor="end" style="fill:var(--series-1)">$50.70 · 97.4%</text></g>
<g class="pt"><title>GPT-6.1 Terra: 95.3% for $6.13</title><circle cx="113.2" cy="263.5" r="7" style="fill:var(--series-6);stroke:var(--bg,#fff);stroke-width:2"/><text x="123.2" y="257.5" text-anchor="start" style="fill:var(--series-6);font-weight:600">GPT-6.1 Terra</text><text x="123.2" y="272.5" text-anchor="start" style="fill:var(--series-6)">$6.13 · 95.3%</text></g>
</svg>
<figcaption>AppleBench score against suite cost at list price, Gold Suite 1.3.</figcaption>
</figure>

| Model | Effort | Score | Raw pass | End-to-end | Suite cost |
|---|---|---|---|---|---|
| GPT-6.2 Sol | Medium | 99.0% | 176/178 | 5/5 | $15.34 |
| Opus 5.5 | Medium | 98.4% | 175/178 | 5/5 | $39.33 |
| Sonnet 5.5 | High | 97.4% | 176/178 | 4/5 | $17.62 |
| Gemini 4 Hydrogen | Medium | 97.4% | 176/178 | 4/5 | $50.70 |
| GPT-6.1 Terra | Medium | 95.3% | 172/178 | 4/5 | $6.13 |

## Same score, different bill

Gemini and Sonnet 5.5 have almost identical results: 176 of 178 tasks, 188 points and 4 of 5 end-to-end jobs each, although they failed different tasks. Sonnet's run cost $17.62 and Gemini's cost $50.70. Gemini's list price is low, at $1.50 per million input tokens and $7.50 per million output, so the difference comes from how much it reads.

## Where the tokens go

We went through the logs of all 178 tasks for Gemini, Opus 5.5, Sonnet 5.5 and GPT-6.2 Sol. Input totals come from the provider's token counts. Build-output figures are estimated from log size, so read those as close rather than exact.

**Gemini reads the raw build log.** Opus and Sonnet filter `xcodebuild` output down to errors and the build result before it reaches the model. Opus leaves 3% of its builds unfiltered and Sonnet leaves 4%. Gemini leaves 79%. A typical Gemini build puts 3.6k tokens into the conversation, compared with 0.2k for Opus, Sonnet and Sol.

**That log gets resent on every turn.** Once a build log is in the conversation, it goes back to the model with every later turn. Across the suite, resent build output is about a quarter of everything Gemini reads. On a typical task it's 36% of the input, and on the worst one (`ops-015`) it's about 59%. Gemini resends about 257k tokens of build output per task on average. Opus resends about 6k.

**Gemini also takes more turns.** A typical task takes it 14 turns. Opus and Sol take 8 and Sonnet takes 6, and every extra turn resends the log again.

| Model | Turns per task (median) | Input per task (median) | Unfiltered builds | Build output resent per task (average) |
|---|---|---|---|---|
| Gemini 4 Hydrogen | 14 | 516k | 79% | ~257k |
| Opus 5.5 | 8 | 107k | 3% | ~6k |
| GPT-6.2 Sol | 8 | 82k | 38% | ~17k |
| Sonnet 5.5 | 6 | 81k | 4% | ~5k |

<figure class="post-figure">
<svg class="post-chart" viewBox="0 0 640 220" width="100%" role="img" aria-labelledby="h2t h2d" style="max-width:640px;display:block;font:13px -apple-system,BlinkMacSystemFont,sans-serif">
<title id="h2t">Average input per task: resent build output and everything else</title>
<desc id="h2d">Gemini 4 Hydrogen: 257k resent build output, 755k everything else; Opus 5.5: 6k resent build output, 187k everything else; GPT-6.2 Sol: 17k resent build output, 162k everything else; Sonnet 5.5: 5k resent build output, 180k everything else</desc>
<rect x="150" y="8" width="12" height="12" rx="2" style="fill:var(--series-1)"/><text x="168" y="18.5" style="fill:var(--ink-2)">Resent build output</text>
<rect x="320" y="8" width="12" height="12" rx="2" style="fill:var(--line-strong)"/><text x="338" y="18.5" style="fill:var(--ink-2)">Everything else</text>
<line x1="150.0" y1="34" x2="150.0" y2="196" style="stroke:var(--line);stroke-width:1"/>
<text x="150.0" y="212" text-anchor="middle" style="fill:var(--ink-3)">0k</text>
<line x1="240.9" y1="34" x2="240.9" y2="196" style="stroke:var(--line);stroke-width:1"/>
<text x="240.9" y="212" text-anchor="middle" style="fill:var(--ink-3)">250k</text>
<line x1="331.8" y1="34" x2="331.8" y2="196" style="stroke:var(--line);stroke-width:1"/>
<text x="331.8" y="212" text-anchor="middle" style="fill:var(--ink-3)">500k</text>
<line x1="422.7" y1="34" x2="422.7" y2="196" style="stroke:var(--line);stroke-width:1"/>
<text x="422.7" y="212" text-anchor="middle" style="fill:var(--ink-3)">750k</text>
<line x1="513.6" y1="34" x2="513.6" y2="196" style="stroke:var(--line);stroke-width:1"/>
<text x="513.6" y="212" text-anchor="middle" style="fill:var(--ink-3)">1000k</text>
<text x="140" y="56.5" text-anchor="end" style="fill:var(--ink);font-weight:600">Gemini 4 Hydrogen</text>
<rect x="150" y="40" width="93.5" height="24" style="fill:var(--series-1)"/>
<rect x="243.5" y="40" width="274.5" height="24" style="fill:var(--line-strong)"/>
<text x="524.0" y="56.5" style="fill:var(--ink);font-weight:600">1012k</text>
<text x="140" y="94.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Opus 5.5</text>
<rect x="150" y="78" width="2.2" height="24" style="fill:var(--series-1)"/>
<rect x="152.2" y="78" width="68.0" height="24" style="fill:var(--line-strong)"/>
<text x="226.2" y="94.5" style="fill:var(--ink);font-weight:400">193k</text>
<text x="140" y="132.5" text-anchor="end" style="fill:var(--ink);font-weight:400">GPT-6.2 Sol</text>
<rect x="150" y="116" width="6.2" height="24" style="fill:var(--series-1)"/>
<rect x="156.2" y="116" width="58.9" height="24" style="fill:var(--line-strong)"/>
<text x="221.1" y="132.5" style="fill:var(--ink);font-weight:400">179k</text>
<text x="140" y="170.5" text-anchor="end" style="fill:var(--ink);font-weight:400">Sonnet 5.5</text>
<rect x="150" y="154" width="1.8" height="24" style="fill:var(--series-1)"/>
<rect x="151.8" y="154" width="65.5" height="24" style="fill:var(--line-strong)"/>
<text x="223.3" y="170.5" style="fill:var(--ink);font-weight:400">185k</text>
</svg>
<figcaption>Average input per task in thousands of tokens: resent build output and everything else, Gold Suite 1.3.</figcaption>
</figure>

The task `ops-014` shows the gap clearly. Opus piped its build through a filter, got back two lines ending in `BUILD SUCCEEDED`, and finished in 7 turns with 99k tokens of input. Gemini ran the same build unfiltered and got back 14.5k tokens of log. It carried that log through its remaining nine turns and finished in 15 turns with 364k tokens of input. Both runs passed the task.

Capping Gemini's build output at Opus's typical size would cut its input across the suite by 28%. The rest of the gap comes from the extra turns.

Gemini 4 Hydrogen is one of the most capable models on AppleBench, and it's cheap per token. For Apple work it ends up as the most expensive model run on the suite so far, because it reads its whole build log and keeps paying for it on every turn after.

Full results and the per-task run are at [applebench.dev/benchmarks/gemini-4-hydrogen]({{ '/benchmarks/gemini-4-hydrogen/' | relative_url }}).
