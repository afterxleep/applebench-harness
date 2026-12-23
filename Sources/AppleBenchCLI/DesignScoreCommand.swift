import AppleBenchCore
import AppleBenchGraders
import ArgumentParser
import Foundation

/// Compares images with a design reference, with the model the `design`
/// grader uses, without building or launching anything. For authoring: finding a
/// task's `zero_distance`, and checking how a change to an app scores.
struct DesignScoreCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "design-score",
        abstract: "Score captures against a design reference."
    )

    @Argument(help: "The reference image.")
    var reference: String

    @Argument(help: "Captures to compare with it.")
    var captures: [String]

    @Option(name: .long, parsing: .upToNextOption, help: "Regions left out, each x,y,width,height as fractions.")
    var ignore: [String] = []

    @Option(name: .long, help: "The task's zero_distance. Without it only distances are printed.")
    var zeroDistance: Double?

    func run() throws {
        let distances = try DesignLook.distances(
            reference: URL(fileURLWithPath: reference),
            captures: captures.map { URL(fileURLWithPath: $0) },
            ignoring: ignore
        )
        for (path, distance) in zip(captures, distances) {
            var line = String(format: "distance %.3f", distance)
            if let zeroDistance {
                line = String(format: "fidelity %5.1f  ", DesignLook.score(distance: distance, zeroDistance: zeroDistance)) + line
            }
            print("\(URL(fileURLWithPath: path).lastPathComponent): \(line)")
        }
    }
}
