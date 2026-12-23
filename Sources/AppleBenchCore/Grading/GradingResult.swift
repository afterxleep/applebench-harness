import Foundation

public struct GradingResult: Sendable, Equatable {
    public let grader: String
    public let passed: Bool
    public let duration: Duration
    public let summary: String
    public let evidence: [Artifact]
    /// A measurement from 0 to 100, for the graders that produce one. `nil`
    /// for every grader whose answer is only pass or fail.
    public let score: Double?
    /// Named numbers a grader reports beside its verdict and never scores,
    /// e.g. compiler warnings or lines of code.
    public let measurements: [String: Double]?

    public init(
        grader: String,
        passed: Bool,
        duration: Duration,
        summary: String,
        evidence: [Artifact] = [],
        score: Double? = nil,
        measurements: [String: Double]? = nil
    ) {
        self.measurements = measurements
        self.grader = grader
        self.passed = passed
        self.duration = duration
        self.summary = summary
        self.evidence = evidence
        self.score = score
    }
}

/// A file produced as grading evidence (logs, xcresult bundles, screenshots),
/// referenced relative to the run directory.
public struct Artifact: Sendable, Codable, Equatable {
    public var name: String
    /// Path relative to the run directory.
    public var path: String

    public init(name: String, path: String) {
        self.name = name
        self.path = path
    }
}
