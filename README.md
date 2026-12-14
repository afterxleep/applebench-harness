# AppleBench

A benchmark harness for AI coding agents doing Apple-platform development.
It gives an agent a checkout of an Xcode project with a task to complete,
then grades the result with `xcodebuild`, XCTest, XCUITest and the app
running on a simulator. Agents do not grade themselves.

Published results and the methodology are at [applebench.dev](https://applebench.dev).
Scored runs use a private task set; the sample tasks here are for trying the
harness and are never scored.

## Requirements

| | |
|---|---|
| macOS | Apple Silicon |
| Xcode | 16 or later |
| Simulator runtime | iOS 26.5 with an `iPhone 17` device type, or override it below |
| XcodeGen | `brew install xcodegen` |

```bash
export APPLEBENCH_SIMULATOR_DEVICE="iPhone 16"
export APPLEBENCH_SIMULATOR_RUNTIME="iOS 18.5"
```

## Try it

```bash
./Scripts/prepare-fixtures.sh

# An agent that changes nothing: a sound task fails.
swift run applebench run runtime-002 --agent fake

# The reference fix: the same task passes.
swift run applebench run runtime-002 --agent solution

# A real model through OpenCode.
swift run applebench run runtime-002 --model openrouter/minimax/minimax-m3

# A whole suite.
./Scripts/run-benchmark.sh --suite dev --model openrouter/minimax/minimax-m3 \
  --api-key-file path/to/key
```

`swift run applebench reset` removes all generated local state.

## Reading a result

Every run writes `result.json` (the verdict), `events.jsonl` (the
trajectory), `logs/` (build and test output) and `diff.patch` (what the
agent changed).

## License

MIT.

Not affiliated with, endorsed by, sponsored by, or funded by Apple Inc.
Apple, Xcode, Swift, SwiftUI, iOS and macOS are trademarks of Apple Inc.,
used here only to say what is being tested.
