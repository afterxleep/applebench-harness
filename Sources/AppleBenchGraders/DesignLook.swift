import AppleBenchCore
import Foundation

/// How alike two screens look, judged by a perceptual image model that runs
/// on this machine.
///
/// The model is DISTS (Ding, Ma, Wang and Simoncelli, 2020), an open model
/// trained and validated against people's ratings of image pairs. It costs
/// nothing, sends nothing anywhere, and gives the same distance for the same
/// two images every time. `Scripts/setup-design-model.sh` installs it once;
/// `Scripts/design-similarity.py` runs it.
///
/// A distance is turned into a score against one anchor: the distance at which
/// a screen is a different screen. Each task records it as `zero_distance`,
/// the distance from its reference to the nearest *other* screen in the
/// suite.
///
/// ```text
/// fidelity = 100 × (1 − distance / zero_distance), never below 0
/// ```
///
/// An identical screen scores 100; a different screen, or an empty one,
/// scores 0.
public enum DesignLook {
    /// The distance of each capture from the reference. 0 is identical.
    ///
    /// `ignoring` are regions as `x,y,width,height` fractions, copied from the
    /// reference into each capture first so they count neither for nor against.
    public static func distances(
        reference: URL, captures: [URL], ignoring regions: [String] = [],
        harnessRoot: URL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    ) throws -> [Double] {
        let environment = ProcessInfo.processInfo.environment
        let home = environment["APPLEBENCH_DESIGN_MODEL_DIR"].map { URL(fileURLWithPath: $0) }
            ?? harnessRoot.appendingPathComponent(".applebench/design-model", isDirectory: true)
        let python = home.appendingPathComponent("venv/bin/python")
        let script = environment["APPLEBENCH_DESIGN_SCRIPT"].map { URL(fileURLWithPath: $0) }
            ?? harnessRoot.appendingPathComponent("Scripts/design-similarity.py")
        guard FileManager.default.isExecutableFile(atPath: python.path),
              FileManager.default.fileExists(atPath: script.path)
        else {
            throw BenchmarkFailure.infrastructureFailure(
                "The design model is not installed; run Scripts/setup-design-model.sh from the harness checkout"
            )
        }

        let process = Process()
        process.executableURL = python
        process.arguments = [script.path, reference.path] + captures.map(\.path)
            + (regions.isEmpty ? [] : ["--ignore"] + regions)
        var variables = environment
        variables["TORCH_HOME"] = home.appendingPathComponent("torch").path
        process.environment = variables
        let output = Pipe(), errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let complaint = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0,
              let line = String(decoding: data, as: UTF8.self).split(separator: "\n").last,
              let document = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
              let distances = document["distances"] as? [Double], distances.count == captures.count
        else {
            throw BenchmarkFailure.infrastructureFailure(
                "The design model failed: " + String(decoding: complaint.suffix(400), as: UTF8.self)
            )
        }
        return distances
    }

    /// The 0 to 100 score for a distance, given the task's anchor.
    public static func score(distance: Double, zeroDistance: Double) -> Double {
        guard zeroDistance > 0 else { return distance <= 0 ? 100 : 0 }
        return min(1, max(0, 1 - distance / zeroDistance)) * 100
    }
}
