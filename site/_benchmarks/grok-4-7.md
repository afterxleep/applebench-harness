---
title: "Grok 4.7, 178/186 passed"
date: 2026-12-02
suite: gold
suite_revision: "2026-12-07"
attempt: "latest"
data: grok-4-7
model: "xai/grok-4.7"
harness: "opencode, opencode 2.3.2, opencode 2.4.4"
tasks: 186
passed: 178
description: >-
  AppleBench results for Grok 4.7 on the Gold Suite:
  178 of 186 tasks completed to a verified result (95.7% pass rate),
  with cost, active time, per-category results,
  and every task.
---
**14 December 2026: cost corrected.** The suite cost $247.24 at list price, not the $189.36 shown before. The earlier figure left out two things xAI charges for: 4.2 million reasoning tokens, billed at the output rate ($25.38), and the doubled rates on the 260 requests whose prompt passed 200,000 tokens ($32.51). Every model's cost was repriced the same way; scores did not change.

**11 December 2026: Gold Suite 1.4.** Eight design-to-code tasks join the suite, 186 tasks in all. In each, the model is handed a picture of one iPhone screen and builds it in SwiftUI, and the running app is scored from 0 to 100 on how closely it matches. Grok 4.7 scored 686 of 800: 480 of 500 on the five everyday screens and 206 of 300 on the three dense ones (96, 100, 97, 96, 91, 61, 81, 64 in task order). The eight tasks cost $78.66 together at list price. The same day composition-005, which had been left unrun when xAI credits ran out, ran and passed. These nine tasks ran on iOS 27.3 after Xcode's update removed the iOS 27.2 simulator; the other 177 results are from iOS 27.2 and are carried over unchanged.

**3 December 2026: first run.** 177 of the 178 tasks were run on 1 to 3 December, one at a time, calling `xai/grok-4.7` through xAI's own API at its documented default effort, `high`. Cost is computed from the list price ($2 in, $6 out, $0.50 cached read per million tokens), with reasoning tokens billed as output, and each request whose prompt is longer than 200,000 tokens at xAI's long-context rates ($4 in, $12 out, $1 cached read).
