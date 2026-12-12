import AppleBenchCore
import ArgumentParser
import Foundation

/// Writes the task weights (1 point a task, 4 for an end-to-end task) for the
/// tasks found in the given runs, as the JSON file the results command scores
/// against. Only the tasks' categories matter, never their verdicts.
struct WeightsCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "weights",
        abstract: "Write the task weights for the tasks in the given runs."
    )

    @Argument(help: "Run directories holding the complete runs to weight from.")
    var paths: [String]

    @Option(name: .long, help: "Write the weights JSON to this file instead of stdout.")
    var output: String?

    func run() throws {
        var runsByModel: [String: [BenchmarkRunResult]] = [:]
        for path in paths {
            let root = URL(fileURLWithPath: path)
            let results = ResultsCommand.collectResults(under: root)
            guard !results.isEmpty else {
                throw ValidationError("No result.json files found under \(root.path)")
            }
            for result in results {
                let key = result.agent.model.map { "\(result.agent.agent) · \($0)" } ?? result.agent.agent
                runsByModel[key, default: []].append(result)
            }
        }

        let weights = AppleBenchScore.weights(for: runsByModel)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(weights.sorted { $0.key < $1.key }.reduce(into: [:]) { $0[$1.key] = $1.value })
        if let output {
            try data.write(to: URL(fileURLWithPath: output))
            FileHandle.standardError.write(Data("Wrote \(weights.count) task weights to \(output)\n".utf8))
        } else {
            FileHandle.standardOutput.write(data)
        }
    }
}
