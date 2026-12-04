import Foundation

/// AppleBench's capability score.
///
/// Every task is worth one point, and every end-to-end task (category
/// `composition`) is worth `endToEndPoints`. The weights are a fixed, published
/// rule: they never depend on how other models did, so adding or removing a
/// model never changes anyone else's score. End-to-end tasks count as four
/// tasks because they are given four standard tasks' time (3600 s against
/// 900 s) to build a whole feature across several layers, and they are the
/// work the benchmark most wants to measure.
///
/// ```text
/// task weight      = 4 for an end-to-end task, 1 for every other task
/// task points      = passed ? weight : 0
/// available points = sum(task weight)
/// score percentage = 100 × earned points / available points
/// ```
///
/// The authored `difficulty` stays in run metadata but has no effect on the
/// score. Cost, tokens and time never change capability points; they are
/// reported as separate measurements.
public enum AppleBenchScore {
    /// Published scores are only comparable within the same scoring spec and
    /// suite revision.
    public static let specification = "fixed-v1"
    /// The points a standard task is worth.
    public static let taskPoints = 1
    /// The points an end-to-end task is worth.
    public static let endToEndPoints = 4

    /// The fixed weight of a task in `category`.
    public static func weight(category: BenchmarkCategory?) -> Int {
        category == .composition ? endToEndPoints : taskPoints
    }

    /// Weights for every task seen in a set of runs, keyed by task identifier.
    /// Only the tasks' categories matter; the verdicts never change a weight.
    public static func weights(for runsByModel: [String: [BenchmarkRunResult]]) -> [String: Int] {
        var weights: [String: Int] = [:]
        for runs in runsByModel.values {
            for result in runs {
                weights[result.task] = weight(category: result.category)
            }
        }
        return weights
    }

    /// Points earned by one task under its weight. A task with no
    /// weight is unscored and returns `nil`; a scored failure returns zero.
    public static func points(passed: Bool, weight: Int?) -> Int? {
        guard let weight, weight > 0 else { return nil }
        return passed ? weight : 0
    }

    public static func points(for result: BenchmarkRunResult, weights: [String: Int]) -> Int? {
        points(passed: result.result.passed, weight: weights[result.task])
    }

    public static func total(for results: [BenchmarkRunResult], weights: [String: Int]) -> Total {
        Total(results: results, weights: weights)
    }

    public struct Total: Sendable, Encodable, Equatable {
        public var specification: String
        public var points: Int
        public var available: Int
        public var scoredRuns: Int
        public var unscoredRuns: Int

        public var fractionOfAvailable: Double {
            available > 0 ? Double(points) / Double(available) : 0
        }

        public var percentage: Double {
            fractionOfAvailable * 100
        }

        enum CodingKeys: String, CodingKey {
            case specification, points, available, percentage
            case fractionOfAvailable = "fraction_of_available"
            case scoredRuns = "scored_runs"
            case unscoredRuns = "unscored_runs"
        }

        public func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(specification, forKey: .specification)
            try container.encode(points, forKey: .points)
            try container.encode(available, forKey: .available)
            try container.encode(fractionOfAvailable, forKey: .fractionOfAvailable)
            try container.encode(percentage, forKey: .percentage)
            try container.encode(scoredRuns, forKey: .scoredRuns)
            try container.encode(unscoredRuns, forKey: .unscoredRuns)
        }

        init(results: [BenchmarkRunResult], weights: [String: Int]) {
            specification = AppleBenchScore.specification
            var earned = 0
            var possible = 0
            var scored = 0
            var unscored = 0

            for result in results {
                guard let taskPoints = AppleBenchScore.points(for: result, weights: weights) else {
                    unscored += 1
                    continue
                }
                scored += 1
                possible += weights[result.task] ?? 0
                earned += taskPoints
            }

            points = earned
            available = possible
            scoredRuns = scored
            unscoredRuns = unscored
        }
    }
}
