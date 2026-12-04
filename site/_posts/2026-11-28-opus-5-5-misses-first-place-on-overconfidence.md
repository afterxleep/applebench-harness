---
title: "Opus 5.5 misses first place on overconfidence"
date: 2026-11-28
lede: "Opus 5.5 lost first place to GPT-6.2 Sol by one task. In both of the deciding tasks it had already found and fixed the real bug, then shipped without checking what came after."
---

> **Run details**<br>
> Suite: AppleBench Gold Suite 1.3 (released 28 November 2026)<br>
> Tasks: 178, including 5 end-to-end jobs<br>
> Effort: each model's default or provider-suggested setting (Opus 5.5: medium)<br>
> Results as of: 28 November 2026
>
> Results in this post apply to Gold Suite 1.3 only. Future suite versions add and change tasks, so numbers from different versions aren't directly comparable.

Opus 5.5 passed 175 of 178 tasks, including all 5 end-to-end jobs. GPT-6.2 Sol passed 176. One task separates second place from first, and Sol passed two of the three tasks Opus missed.

Opus checks its work on most tasks. It didn't miss these three because they were hard either. In every failed run it found the real cause and fixed it correctly. It failed on what came after the fix. It added a change nobody asked for, or it tested its own assumption instead of the real project, and then it called the task done.

It doesn't hide this. Its final reports say plainly what it didn't verify. It just stops there instead of finding another way to verify it.

## Two examples

Both come from tasks Opus failed and Sol passed. In each one Opus had already found the bug and written the right fix before things went wrong.

### The extra line

A screen loses data when you navigate away. Opus finds the bug and fixes it in a few steps. Then it adds an extra line nobody asked for, in a file that's missing the import that line needs. Its own build fails. Opus reads the failure as an environment problem and finishes with "no reason to think the change breaks the build." The build is the first thing the grader checks.

Sonnet 5.5 made only the fix on the same task and passed.

### Tested on the Mac

The project is an iOS app and has no other target. Opus never opens a simulator. It writes its own mock, runs it on the Mac, builds the app for the Mac, and every case passes. The grader runs the tests on an iOS simulator, and they fail there. Every other model in the top six passed this task.

## What it costs

First place.

Opus lost it by one task, and the two that decided it were tasks it had already solved. It found the right bug and wrote the right fix. Then it tripped on something it added, or on something it didn't bother to check.

Its own build failed and it blamed the sandbox. The project only runs on iOS and it never opened a simulator. Both times its report said it hadn't verified the fix, and both times it shipped anyway.

Opus knows these frameworks as well as any model on the board. It just trusts its own answer more than the build output in front of it, and AppleBench only counts what builds and passes on the real target.

It also costs $39.33 to finish second. Sol finished first for $15.34.

Full results are at [applebench.dev/benchmarks/claude-opus-5-5]({{ '/benchmarks/claude-opus-5-5/' | relative_url }}).
