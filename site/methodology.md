---
title: Methodology
permalink: /methodology/
kicker: AppleBench / Methodology
lede: >-
  How the current Gold Suite is executed, isolated, validated, and reported.
description: >-
  AppleBench's execution model, isolation guarantees, recorded variables, and
  the failure modes it is built to avoid.
---
{% assign suite = site.data.suite_revisions | where: "current", true | first %}

{% assign current_suite = site.data.suite_revisions | where: "current", true | first %}

<nav class="article-index" aria-label="On this page">
  <p>On this page</p>
  <ol>
    <li><a href="#the-run">The run</a></li>
    <li><a href="#the-separation-that-matters">Separation</a></li>
    <li><a href="#what-is-recorded">Recorded evidence</a></li>
    <li><a href="#validation-before-publication">Validation</a></li>
    <li><a href="#reading-the-results">Reading results</a></li>
    <li><a href="#grading-against-the-device">Device grading</a></li>
    <li><a href="#reading-a-published-number">Reading a result</a></li>
    <li><a href="#suite-revisions">Suite revisions</a></li>
    <li><a href="#known-limits">Known limits</a></li>
  </ol>
</nav>

## The run

```text
Task (YAML)
  ↓
AppleBench Runner        validates environment, creates isolated workspace
  ↓
AgentAdapter             launches the agent CLI non-interactively
  ↓
Agent modifies isolated workspace   (never sees grader configuration)
  ↓
Agent exits (or is terminated at the wall-clock limit)
  ↓
Runner captures the diff and adds the withheld tests
  ↓
Independent AppleBench graders      fresh xcodebuild / tests / runtime checks
  ↓
result.json + events.jsonl + diff.patch
```

Every run gets a fresh clone at the exact task commit, verified clean before
the agent starts, and a dedicated simulator created for the run and deleted
afterwards. Grading never touches a dirty checkout from another run. The Gold Suite
contains {{ suite.gold_tasks }} tasks and is identified in report data by
revision `{{ suite.id }}`.

## The separation that matters

**Graded tests are withheld.** The tests that decide a task are not in the
agent's checkout; they are added only after the agent has exited and its diff
has been captured, so grader-owned files are never attributed to the model.

**Grading uses fresh derived data.** The agent's own successful build never
counts as evidence. If the agent built it and the independent grader cannot,
the grader wins.

**The run is sealed and audited.** The agent runs in a macOS sandbox that
allows its own workspace and the Apple toolchain and denies everything else,
with network access limited to its model provider. Every run is reviewed for
attempts to reach anything outside its workspace; a run that reached
benchmark material is void.

**The timeout is enforced by the harness, not the agent.** On expiry the whole
process tree is terminated, the timeout is recorded, and grading still runs
against whatever the agent left behind.

## What is recorded

Every run keeps its complete trajectory (one structured event per line), a
machine-readable verdict, everything the agent changed, an environment
snapshot, and the build and test logs.

`result.json` carries the verdict, the task's category and difficulty, each
grader's outcome with duration and evidence, git change statistics, token and
cost usage as reported by the agent CLI, and trajectory metrics **derived from
the event log** rather than from anything the agent said about itself: tool
calls, commands executed, build and test invocations, output volume, and
phase durations.

## Honest about absence

Token counts are extracted from the agent CLI's structured event stream and
left absent when the provider does not report them. Provider-reported dollar
cost is retained as raw telemetry, but it is not the cross-model cost measure.

**Published cost uses a pinned list price.** Fresh input, output, reasoning,
cached reads and cache writes are priced from the pinned model catalog whenever
their token counts are available, one model request at a time. A provider-reported `$0` therefore does not mean a free
run. If the token categories needed for list pricing are absent, the public
table marks that task's list cost as unavailable rather than inventing zero.

## Two failures that are not the same thing

A grader returning **FAIL** is a valid benchmark result. It counts in the
denominator.

A grader that **cannot execute**, because `xcodebuild` will not launch or the
`.xcresult` is malformed, is not a result at all. It is recorded as `errored`,
excluded from pass rates, and reported separately. Collapsing the two would
let a broken machine quietly deflate a model's result.

Similarly, an agent timing out and the final workspace passing are recorded as
two separate facts. An agent can exceed its budget and still have left the
repository in a working state; both things are true, and the record says both.

## Validation before publication

Validation happens at three boundaries:

1. **Task admission.** An unchanged fixture must fail, and the authored
   reference repair must pass.
2. **Run integrity.** Run review reconciles task IDs, model identity,
   configuration, verdicts, event ordering, diffs, grader evidence, and suite
   coverage against the archived run directories. A pass without grader
   evidence is not accepted.
3. **Report integrity.** JSON totals, CSV rows, unique task counts, category
   totals, pass counts, and list-price calculations must agree before the site
   is built. Public copies remove private assertion details and legacy aggregate
   fields.

An ordinary model failure is retained. A run is replaced only when the task
contract changed or the measurement was invalidated by infrastructure, such as
a missing macOS permission or a breach of the sandbox. When saved artifacts
prove a grader verdict wrong without another model call, the correction is
recorded as an adjudication instead of rewriting the original result. Published
pages disclose replacements and material corrections.

The Gold Suite gives end-to-end tasks a 3,600-second wall-clock ceiling and a
1,000,000-token safety ceiling because their workflows are materially larger.
Those are execution limits, not inputs to pass rate.

## Reading the results

AppleBench does not collapse capability, money, and time into one rating. The
results keep those measurements separate:

- **AppleBench score** is the primary capability result: points earned divided
  by points available, shown from 0 to 100. A verified pass earns the task's
  points (100, or 500 for an end-to-end task); a failure earns zero while its
  points remain in the denominator. A task graded by similarity earns the
  share of its points that its similarity score gives it.
- **Points** are the same result before the division: points earned out of
  points available. They are published beside the score so it can be checked
  by adding up the task rows.
- **Cost per percentage point** is total recorded list-price spend divided by
  the model's score on the 0–100 scale. Every failed attempt remains in the
  numerator and earns nothing, so an expensive failure makes this number
  worse.
- **Active time per percentage point** is all time in the agent phase divided
  by the model's score on the 0–100 scale. Failed attempts remain in the
  numerator here too. Provider latency contributes to this operational
  measurement.
- **Suite cost and wall-clock time** show the absolute resources consumed.

Tokens and tool calls remain available for diagnosis. They are not ranking
inputs: token prices vary by model, and raw tool-call counts can punish useful
build/test loops or be reduced by batching unrelated shell work.

The leaderboard is ordered by AppleBench score. Points, cost, and active
time sit beside it so the result can be read without hiding the underlying
count or choosing a price-versus-capability exchange rate. Results are
only compared within the same suite revision and attempt rule.

### Scoring

Every task is worth 100 points and every end-to-end task 500. The points are a
fixed rule, never derived from how other models did:

```text
task points       = 500 for an end-to-end task, 100 for every other task
earned points     = task points                      for a verified pass
                  = task points × similarity / 100   for a task graded by similarity
                  = 0                                 for a failure
AppleBench score  = 100 × earned points / available points
```

End-to-end tasks count as five because each is about five times the work of a
standard task: it builds or repairs a complete product workflow across several
frameworks. The time a task is given plays no part in its points. They are the
closest the suite comes to day-to-day work, and the work the benchmark most
wants to measure. With five of them in {{ suite.gold_tasks }} tasks, they hold
2,500 of the 20,600 available points.

- Every task but the eight design-to-code tasks is binary: pass or fail, all of its
  points or none.
- A design-to-code task is the one exception to all or nothing. Its grader launches
  the app, captures the screen, and compares the capture with the picture the
  agent was handed, giving a likeness from 0 to 100; the task earns that share
  of its 100 points. See [Design-to-code tasks](#design-to-code-tasks).
- A model's score depends only on its own runs. Publishing, rerunning or
  removing another model never changes it.
- The authored `difficulty` field stays in the raw run metadata, but it has no
  effect on the score.
- The points table is published at
  [`task_weights.json`]({{ '/task_weights.json' | relative_url }}), and every
  task row in the public CSV carries its points, so any score can be
  recomputed by hand.

Points earned and points available are always published beside the score, and
each task row shows what it earned. Cost, tokens and time never change the
score; they are reported separately.

Scores are measured from one attempt per task. When models are a task or two
apart, the difference is within what a second attempt could change, so read
close scores as a tie.

Changing the points rule creates a new scoring specification; stored run
verdicts are rescored without calling a model again.

## Grading against the device

Build, XCTest, project, file, mutation, trajectory, runtime, and UI-flow
graders cover different contracts. A task passes only when every grader named
by that task passes; there is no partial credit outside the
[design-to-code tasks](#design-to-code-tasks). The build and test graders use
fresh derived data, while runtime and UI-flow graders install and launch the
app on the run's dedicated simulator.

Device grading puts the simulator into a named state, drives the app, and
judges the accessibility tree, process state, files, or screenshots it leaves.
This covers defects that a default build cannot expose: a layout that breaks
when the phone turns, a list ordered incorrectly in another language, or a
button left underneath the keyboard.

**Why this needs the device and not a test target.** Appearance, Dynamic Type
and contrast have `simctl` equivalents. Orientation and system language do
not: rotation is a GSEvent plus a poll of the device's own preferences until
the physical orientation actually matches, and language is a write to the
global preferences plist followed by a reboot. Hardware buttons have no
`simctl` verb at all: Home, lock, the app switcher.

**The UI-flow assertions live outside the workspace.** They are written in the
private task definition, not in a test target, so a fixture graded this way can
ship with no tests at all. The agent receives an app with nothing in it
describing the private assertions. What can be asserted is deliberately small
and entirely mechanical:
text present or absent, rows in a given order reading down the screen, an
element inside the window, a minimum size, two elements not overlapping, one
element clear of another, the device's physical orientation.

**Colour is the exception, and it is answered by comparison rather than by a
reference image.** An accessibility tree carries labels, values and frames; it
carries nothing about how anything looks, so a hardcoded palette used to be
ungradeable here. It does not need a golden file or a tolerance anyone has to
tune. A screen reading semantic colours **renders differently** in light and
dark. A screen with its colours written in renders the same picture twice, and
that is the check.

**Each task is graded in both states.** The state the defect appears in, and
the default one it was written in. A fix that works rotated and breaks upright
fails, and so does a fix that pins the behaviour to one language instead of
following the reader's.

**The data is pinned separately.** Driving the app proves what it does; it
cannot prove *why* it does it. An agent can make a name fit by shortening the
name, make a count right by deleting the row that made it wrong, or make a
Turkish casing bug irrelevant by upper-casing the data it operates on. Where
that is possible the task also asserts, as text, that the data the defect
depends on is still there.

## Design-to-code tasks

Design-to-code tasks measure a model's ability to turn an image into a properly built
SwiftUI view, and how close the result is to the original design.

Much of the work on an Apple platform starts from a picture: a designer hands
over a screen and an engineer builds it. Eight tasks in the Gold Suite measure
that directly.

**What the agent gets.** An empty SwiftUI app, the photographs the screen
uses already in its asset catalog, and one picture of the finished screen on
an iPhone. The prompt asks it to build that screen, and says how it will be
judged. There are no tests to read and nothing to fix; the picture is the
whole brief.

**The eight screens.** Five are everyday layouts: a welcome screen, a
message list, a profile, a recipe, a travel home screen. Three are dense,
layered ones: a dark portfolio dashboard with charts, a music player over
blurred artwork, and a fitness summary with rings, cards and a route map. The dense screens are where models separate.

**How it is scored.** The grader builds the agent's app, launches it once on
an iPhone 17 simulator in a fixed state, and captures the screen. The capture
is compared with the design by a perceptual image-similarity model (DISTS),
which judges structure and texture the way a person comparing two screenshots
would, not pixel by pixel. The status bar is left out of the comparison.

```text
likeness = 100 × (1 − distance to the design ÷ zero distance), kept within 0 to 100
points   = likeness, rounded to a whole number (a half rounds up)
```

The zero distance is fixed for each task: it is how far the design is from
the nearest other screen in the suite. A capture that looks no more like the
design than a different screen does scores 0, and a capture indistinguishable
from the design scores 100. There is no pass mark; a design-to-code task always earns
its likeness as points.

The score is stricter than the eye. A screen most people would call right
typically lands between 85 and 95, because text a point or two out of place,
a slightly different shadow, or a softer gradient all count.

**What scores 0 whatever it looks like.** A screen is something a person
uses, so two shortcuts are refused:

- Text that is not text. The words in the design have to be real text in the
  running app, readable by assistive technology, not painted into a picture.
- The picture itself. An app that ships an image the size of the screen is
  not a built screen.

An app that does not build or does not launch also scores 0.

**Models that cannot see.** A model without image input still gets the same
task. It has to measure the picture with tools instead of looking at it:
reading the text with on-device recognition and sampling colours and edges
from the pixels. That works, and it takes many more steps, which shows up in
the cost and time columns rather than in the score.

**Why the pictures are not published.** The designs and the reference
screens are withheld, like every answer in the suite, and so are the models'
own captures: a capture that scores 100 is the design. A published picture
with its score would be a training example for exactly these eight tasks.

Each design-to-code task is one row in a model's task table, and its points
count in the model's score like any other task.

## Reading a published number

A pass rate is meaningless without its conditions. Every published run states:

1. **Which suite revision.** Current results use the Gold Suite, identified by
   revision `{{ suite.id }}`. The sample tasks that ship with the harness are for
   inspection and development, never for published measurement.
2. **Which model, through which harness, at what reasoning effort.** The
   harness is held constant so the model is the only variable, and effort is
   stated because a model at high effort and the same model at low effort are
   two different results.
3. **Which environment.** Xcode version and build, macOS version, simulator
   model and runtime.
4. **Which attempt counts.** When a task was re-run after an infrastructure
   failure, the selection rule changes the headline. A reader cannot infer it
   from the data, so it is stated.

That fourth one is the easiest to get wrong and the least visible. "Latest
attempt," "best attempt," and "first attempt" produce materially different
numbers from the same set of runs.

### Reasoning effort

**Every model is run at its provider's default effort.** That is the thinking
level the provider suggests and the one most people use, so a score describes a
model as it is normally run. Raising effort to `high`, `xhigh` or `max` costs far
more per task and is not how models are usually used, so it is not the basis of
the headline results. Models are compared at what each provider ships as its
default, and the effort is stated on every result. Other configurations (higher
effort, other permission modes) will be run and published separately and
labelled as such.

The ladder is not the same everywhere. Some models take `low` through `max`,
some only toggle reasoning on and off, and some expose no selectable level at
all. So the default comes from a pinned policy of what each provider documents,
not from a hardcoded word. Asking a model for an effort it does not have is an
invalid request.

Where a model exposes no ladder, the run page says so. It does not report
"maximum", because there is no such setting to have chosen, and a report that
claimed one would be describing a decision nobody made.

### Cost

**Cost is the model owner's list price**, from a pinned snapshot of
[models.dev](https://models.dev), the same registry the agent CLI reads. Every
run page states the retrieval date. The price is pinned rather than fetched, so
a published result does not move when a provider changes its rates; refreshing
it is a deliberate act that shows up as a diff.

Two token categories, because they bill differently. Fresh input and output are
charged at the headline rate. **Cached prompt tokens** are the conversation an
agent re-sends on every step. They are charged at a much lower cached rate, and
they are the majority of what an agentic run reads: roughly seven cached tokens
for every fresh one here.

**Reasoning tokens** are what a model spends thinking before it answers. They
are billed at the output rate, on top of the visible output.

**Long-context requests.** Some providers charge more for a request whose
prompt is past a size: xAI doubles every Grok 4.7 rate past 200,000 tokens, and
OpenAI and Anthropic list such tiers for some models. Each request is priced at
the rate its own prompt size falls in, so a run is priced request by request,
never from its totals.

The token figure on a run page is input, output and reasoning, and excludes
cache. It means "what the model produced and was newly given" rather than "how
long the conversation got"; cost still includes cached input.

Until 14 December 2026 published costs left out reasoning tokens and the
long-context rates. Every model was repriced then from its recorded requests;
no score changed.

A cost computed from a token count that is missing a category can be wrong by
multiples, not merely rounding. Publication therefore validates every available
token category against the pinned catalog, reports missing list-cost rows, and
keeps provider cost separate. The two values may legitimately differ when a
provider reports zero or uses a routed price.

## Suite revisions

A pass rate is a fraction of a particular set of tasks. Change the set and the
number moves without any model having changed, so every published run records
the **suite revision** it was measured on, and results are only comparable
within one. A run measured on a superseded revision carries a banner saying so.

Each revision states what changed and why:

{% assign revisions = site.data.suite_revisions %}
{% for revision in revisions %}
### {{ revision.name }}{% if revision.current %} (current){% endif %}

{{ revision.gold_tasks }} scoring tasks. {{ revision.summary }}
{% if revision.changes %}
{% for change in revision.changes %}- {{ change }}
{% endfor %}{% endif %}
{% endfor %}

The bar a task has to clear to be in the set at all: it must fail for an agent
that changes nothing, and pass once the reference fix is applied. A task that
passes unfixed hands out free marks; one that fails even when fixed takes them
away whatever the agent did. Neither measures the model. The whole suite is
checked against that bar before a scoring run.

## Known limits

- **Difficulty is authored, not measured.** It is one person's comparative
  judgment within a category, and it is calibrated by observing which tasks
  models actually fail. Treat it as a label, not a metric.
- **Single-run results are noisy.** Agent behavior varies between runs on the
  same task. A single pass is weak evidence; `--runs N` exists for this reason.
- **The set is small.** {{ current_suite.gold_tasks }} tasks is enough to see capability gaps by category
  and nowhere near enough for a significance claim. None is made.
- **Cost depends on complete token telemetry.** Pinned list prices make provider
  routes comparable only when the required fresh and cached token categories
  were reported. Missing rows remain visible and are not treated as free.
