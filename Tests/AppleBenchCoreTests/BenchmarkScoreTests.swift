import Foundation
import Testing
@testable import AppleBenchCore

@Suite("AppleBench points")
struct BenchmarkScoreTests {
    private func makeResult(
        task: String,
        model: String = "vendor/model-1",
        category: BenchmarkCategory = .build,
        passed: Bool = true,
        costUSD: Double? = 0.01,
        activeTimeSeconds: Double? = 120
    ) -> BenchmarkRunResult {
        var metrics = TrajectoryMetrics(events: [])
        metrics.agentDurationSeconds = activeTimeSeconds
        return BenchmarkRunResult(
            runID: "2026-01-01T000000-\(task)-opencode",
            task: task,
            category: category,
            difficulty: 5,
            tags: [],
            agent: AgentMetadata(agent: "opencode", model: model),
            environment: .init(macos: "27.0", architecture: "arm64", xcode: "27.0", xcodeBuild: "27A1"),
            result: .init(passed: passed, durationSeconds: 1, agentTermination: .completed),
            usage: AgentUsage(totalTokens: 10_000, estimatedCostUSD: costUSD),
            metrics: metrics,
            graders: [],
            git: .init(baseCommit: "abc123", filesChanged: 1, insertions: 1, deletions: 0),
            artifacts: .init(events: "events.jsonl")
        )
    }

    private func runsByModel(_ spec: [(model: String, task: String, passed: Bool)]) -> [String: [BenchmarkRunResult]] {
        var grouped: [String: [BenchmarkRunResult]] = [:]
        for entry in spec {
            grouped[entry.model, default: []].append(makeResult(task: entry.task, model: entry.model, passed: entry.passed))
        }
        return grouped
    }

    @Test("A standard task is worth 100 points and an end-to-end task 500")
    func fixedWeights() {
        #expect(AppleBenchScore.weight(category: .build) == 100)
        #expect(AppleBenchScore.weight(category: nil) == 100)
        #expect(AppleBenchScore.weight(category: .composition) == 500)
    }

    @Test("Weights never depend on which models passed")
    func weightsIgnoreVerdictsAndPool() {
        let one = AppleBenchScore.weights(for: [
            "m1": [makeResult(task: "e2e", model: "m1", category: .composition, passed: true),
                   makeResult(task: "plain", model: "m1", passed: false)],
        ])
        let many = AppleBenchScore.weights(for: [
            "m1": [makeResult(task: "e2e", model: "m1", category: .composition, passed: false),
                   makeResult(task: "plain", model: "m1", passed: true)],
            "m2": [makeResult(task: "e2e", model: "m2", category: .composition, passed: false),
                   makeResult(task: "plain", model: "m2", passed: false)],
            "m3": [makeResult(task: "never", model: "m3", category: .composition, passed: false)],
        ])
        #expect(one == ["e2e": 500, "plain": 100])
        #expect(many == ["e2e": 500, "plain": 100, "never": 500])
    }

    @Test("Adding a model never changes another model's score")
    func scoreIsPoolIndependent() {
        let mine = [makeResult(task: "e2e", category: .composition, passed: true),
                    makeResult(task: "plain", passed: false)]
        let alone = AppleBenchScore.total(for: mine, weights: AppleBenchScore.weights(for: ["me": mine]))
        let other = [makeResult(task: "e2e", model: "x", category: .composition, passed: false),
                     makeResult(task: "plain", model: "x", passed: true)]
        let pooled = AppleBenchScore.total(for: mine, weights: AppleBenchScore.weights(for: ["me": mine, "x": other]))
        #expect(alone == pooled)
        #expect(alone.points == 500 && alone.available == 600)
    }

    @Test("Authored difficulty does not change the score")
    func difficultyDoesNotChangePoints() {
        let weights = ["task": 500]
        let easy = makeResult(task: "task", passed: true)
        #expect(AppleBenchScore.points(for: easy, weights: weights) == 500)
    }

    @Test("A pass earns the full weight and a failure earns none")
    func verdictDeterminesEarnedPoints() {
        #expect(AppleBenchScore.points(passed: true, weight: 167) == 167)
        #expect(AppleBenchScore.points(passed: false, weight: 167) == 0)
        #expect(AppleBenchScore.points(passed: true, weight: nil) == nil)
        #expect(AppleBenchScore.points(passed: true, weight: 0) == nil)
    }

    @Test("Cost and time do not change capability points")
    func resourcesDoNotChangePoints() {
        let weights = ["fast": 500, "slow": 500]
        let efficient = makeResult(task: "fast", costUSD: 0, activeTimeSeconds: 1)
        let expensive = makeResult(task: "slow", costUSD: 100, activeTimeSeconds: 100_000)
        #expect(AppleBenchScore.points(for: efficient, weights: weights) == 500)
        #expect(AppleBenchScore.points(for: expensive, weights: weights) == 500)
    }

    @Test("Total percentage is earned weight divided by available weight")
    func totalUsesWeights() {
        let weights = ["easy": 500, "hard": 100]
        let total = AppleBenchScore.total(for: [
            makeResult(task: "easy", passed: false),
            makeResult(task: "hard", passed: true),
        ], weights: weights)
        #expect(total.points == 100)
        #expect(total.available == 600)
        #expect(total.fractionOfAvailable == 100.0 / 600.0)
        #expect(total.percentage == (100.0 / 600.0) * 100.0)
    }

    @Test("Runs without a weight stay visible but are not scored")
    func unweightedRunsAreUnscored() {
        let total = AppleBenchScore.total(for: [
            makeResult(task: "scored"),
            makeResult(task: "missing"),
        ], weights: ["scored": 100])
        #expect(total.points == 100)
        #expect(total.available == 100)
        #expect(total.scoredRuns == 1)
        #expect(total.unscoredRuns == 1)
    }

    @Test("Scoring two sets separately and adding them equals scoring the union")
    func scoreIsAdditiveAcrossTaskSets() {
        let weights = ["build-001": 100, "ops-001": 500, "widget-001": 125, "swiftdata-001": 100]
        let first = AppleBenchScore.total(for: [
            makeResult(task: "build-001", passed: true),
            makeResult(task: "ops-001", passed: false),
        ], weights: weights)
        let second = AppleBenchScore.total(for: [
            makeResult(task: "widget-001", passed: true),
            makeResult(task: "swiftdata-001", passed: true),
        ], weights: weights)
        let union = AppleBenchScore.total(for: [
            makeResult(task: "build-001", passed: true),
            makeResult(task: "ops-001", passed: false),
            makeResult(task: "widget-001", passed: true),
            makeResult(task: "swiftdata-001", passed: true),
        ], weights: weights)

        #expect(first.points + second.points == union.points)
        #expect(first.available + second.available == union.available)
    }

    @Test("An empty set scores zero percent")
    func emptySetIsSafe() {
        let total = AppleBenchScore.total(for: [], weights: [:])
        #expect(total.points == 0)
        #expect(total.available == 0)
        #expect(total.fractionOfAvailable == 0)
        #expect(total.percentage == 0)
    }

    @Test("A similarity-graded task earns that share of its points")
    func similarityEarnsItsShare() {
        #expect(AppleBenchScore.points(passed: true, similarity: 82.4, weight: 100) == 82)
        #expect(AppleBenchScore.points(passed: true, similarity: 100, weight: 100) == 100)
        #expect(AppleBenchScore.points(passed: false, similarity: 82.4, weight: 100) == 0)
        #expect(AppleBenchScore.points(passed: true, similarity: 140, weight: 100) == 100)
        #expect(AppleBenchScore.points(passed: true, similarity: 50, weight: nil) == nil)

        var designed = makeResult(task: "design", passed: true)
        designed.graders = [
            .init(name: "build", passed: true, durationSeconds: 1, summary: "", evidence: []),
            .init(name: "design", passed: true, durationSeconds: 1, summary: "", evidence: [], score: 61.5),
        ]
        #expect(AppleBenchScore.similarity(of: designed) == 61.5)
        #expect(AppleBenchScore.points(for: designed, weights: ["design": 100]) == 62)
        let total = AppleBenchScore.total(for: [designed, makeResult(task: "plain")], weights: ["design": 100, "plain": 100])
        #expect(total.points == 162 && total.available == 200)
    }

    @Test("The score records the fixed-v2 specification")
    func specificationIsFixed() {
        #expect(AppleBenchScore.specification == "fixed-v2")
        let total = AppleBenchScore.total(for: [makeResult(task: "task")], weights: ["task": 1])
        #expect(total.specification == "fixed-v2")
    }
}
