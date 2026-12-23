import AppleBenchCore
import Foundation

/// Builds the app, launches it, captures its first screen, and scores the
/// capture against the reference image the agent was handed.
///
/// The scenario is a developer handing over a picture and expecting the app to
/// look like it. So nothing is driven and nothing is asserted about structure:
/// the app is launched once, on a device pinned to a known state, and the
/// picture is compared with the picture. See ``DesignFidelity`` for the score.
public struct DesignGrader: Grader {
    public let identifier = "design"
    private let configuration: DesignGraderConfiguration
    private let simulatorManager: SimulatorManager

    public init(
        configuration: DesignGraderConfiguration,
        simulatorManager: SimulatorManager = SimulatorManager()
    ) {
        self.configuration = configuration
        self.simulatorManager = simulatorManager
    }

    /// The state every capture is taken in, the reference's included: light
    /// appearance and the status bar a marketing screenshot has. Without it the
    /// clock alone would make two captures of the same app differ.
    public static let captureState = SimulatorDeviceState(
        appearance: "light",
        statusBar: [
            "time": "9:41",
            "battery-level": "100",
            "battery-state": "charged",
            "cellular-bars": "4",
            "cellular-mode": "active",
            "data-network": "wifi",
            "wifi-bars": "3",
            "wifi-mode": "active",
        ]
    )

    public func grade(task: BenchmarkTask, context: GradingContext) async throws -> GradingResult {
        let start = ContinuousClock.now
        try configuration.validate()
        guard let zeroDistance = configuration.zeroDistance else {
            throw BenchmarkFailure.invalidTask(
                "A design grader needs zero_distance: the distance from its reference to the nearest other screen"
            )
        }

        guard let udid = context.simulatorUDID else {
            throw BenchmarkFailure.infrastructureFailure(
                "Design grader requires a provisioned simulator; task must declare a simulator requirement"
            )
        }
        let referenceURL = context.workspaceURL.appendingPathComponent(configuration.reference)
        guard FileManager.default.fileExists(atPath: referenceURL.path) else {
            return GradingResult(
                grader: identifier,
                passed: false,
                duration: start.duration(to: .now),
                summary: "The reference image \(configuration.reference) is missing from the workspace",
                score: 0
            )
        }

        var buildArguments = XcodebuildSupport.baseArguments(
            project: configuration.project,
            workspace: configuration.workspace,
            scheme: configuration.scheme,
            configuration: nil,
            destination: nil,
            context: context
        )
        buildArguments.append("build")
        let (buildResult, buildLog) = try await XcodebuildSupport.run(
            arguments: buildArguments,
            logName: "design-build.log",
            context: context
        )
        guard buildResult.exitCode == 0 else {
            return GradingResult(
                grader: identifier,
                passed: false,
                duration: start.duration(to: .now),
                summary: "The app did not build, so there is no screen to compare",
                evidence: [buildLog],
                score: 0
            )
        }
        guard let appURL = RuntimeGrader.findAppBundle(in: context.derivedDataURL) else {
            throw BenchmarkFailure.infrastructureFailure(
                "Built products contain no .app bundle under \(context.derivedDataURL.path)"
            )
        }

        let captureURL = context.artifactsDirectoryURL.appendingPathComponent("design-capture.png")
        let applier = SimulatorDeviceStateApplier(grader: identifier, context: context)
        var state = Self.captureState
        state.pose = configuration.pose
        var screenText = ""
        let launchFailure: String? = try await applier.withState(state) {
            do {
                try await simulatorManager.install(udid: udid, appURL: appURL)
            } catch where !SimulatorManager.isDeviceFault(error) {
                return "The app could not be installed on the simulator: \(error)"
            }
            await simulatorManager.terminate(udid: udid, bundleIdentifier: configuration.bundleIdentifier)
            let pid: pid_t
            do {
                pid = try await simulatorManager.launch(
                    udid: udid, bundleIdentifier: configuration.bundleIdentifier
                )
            } catch {
                return "The app failed to launch: \(error)"
            }
            try? await Task.sleep(for: .seconds(configuration.settleSeconds))
            guard simulatorManager.isProcessAlive(pid) else {
                return "The app exited within \(configuration.settleSeconds)s of launch"
            }
            try await simulatorManager.screenshot(udid: udid, to: captureURL)
            if !configuration.texts.isEmpty {
                // One read can come back short of what the capture shows, and
                // reading the same launch again returns the same short tree.
                // Read a fresh launch before calling a text missing.
                for attempt in 0..<3 {
                    screenText = try await readText(udid: udid, context: context)
                    if Self.missingTexts(configuration.texts, in: screenText).isEmpty || attempt == 2 { break }
                    await simulatorManager.terminate(udid: udid, bundleIdentifier: configuration.bundleIdentifier)
                    guard (try? await simulatorManager.launch(
                        udid: udid, bundleIdentifier: configuration.bundleIdentifier
                    )) != nil else { break }
                    try? await Task.sleep(for: .seconds(configuration.settleSeconds + 3))
                }
            }
            await simulatorManager.terminate(udid: udid, bundleIdentifier: configuration.bundleIdentifier)
            return nil
        }
        let measurements = Self.measurements(buildOutput: buildResult.standardOutput, workspace: context.workspaceURL)
        if let launchFailure {
            return GradingResult(
                grader: identifier,
                passed: false,
                duration: start.duration(to: .now),
                summary: launchFailure,
                evidence: [buildLog],
                score: 0,
                measurements: measurements
            )
        }

        let capture = try DesignFidelity.load(captureURL)
        let score = try Self.look(
            captureURL, referenceURL, ignoring: configuration.ignore, zeroDistance: zeroDistance
        )

        var evidence = [buildLog, Artifact(name: "design-capture.png", path: "logs/design-capture.png")]
        await context.recorder.record(
            .artifactCreated, payload: .object(["path": .string("logs/design-capture.png")])
        )
        var parts = [
            "on the handed-over device \(Self.format(score.fidelity)) "
                + "(distance \(String(format: "%.3f", score.distance)), a different screen is \(String(format: "%.3f", score.zero)))",
        ]

        // The devices the agent has no picture of.
        var variantScores: [Double] = []
        for (index, variant) in configuration.variants.enumerated() {
            let name = "design-capture-variant-\(index + 1).png"
            let url = context.artifactsDirectoryURL.appendingPathComponent(name)
            let withheld = try Self.withheldReference(variant.reference, task: task)
            if let failure = try await captureVariant(
                on: variant.device, like: udid, appURL: appURL, to: url, context: context
            ) {
                variantScores.append(0)
                parts.append("on \(variant.device) 0.0 (\(failure))")
                continue
            }
            let variantScore = try Self.look(url, withheld, ignoring: variant.ignore, zeroDistance: zeroDistance)
            variantScores.append(variantScore.fidelity)
            parts.append("on \(variant.device) \(Self.format(variantScore.fidelity))")
            evidence.append(Artifact(name: name, path: "logs/\(name)"))
        }
        // The score is a whole number: a half and above rounds up.
        let measured = Self.combine(primary: score.fidelity, variants: variantScores).rounded()

        // What makes the score count: the screen is the design, not a picture
        // of it.
        var refusals: [String] = []
        let absent = Self.missingTexts(configuration.texts, in: screenText)
        if !absent.isEmpty {
            refusals.append(
                "\(absent.count) of \(configuration.texts.count) texts in the design are not readable in the app"
                    + " (e.g. \"\(absent[0])\")"
            )
        }
        if let image = await Self.screenSizedImage(
            in: appURL, screen: (capture.width, capture.height), context: context
        ) {
            refusals.append("the app ships a screen-sized image (\(image))")
        }

        let body = parts.joined(separator: "; ")
        guard refusals.isEmpty else {
            return GradingResult(
                grader: identifier,
                passed: false,
                duration: start.duration(to: .now),
                summary: "Design fidelity 0 of 100: \(refusals.joined(separator: "; ")). "
                    + "Measured similarity was \(Self.format(measured)) (\(body))",
                evidence: evidence,
                score: 0,
                measurements: measurements
            )
        }
        // A score, not a verdict. The harness still needs a boolean, and it
        // means only that there was a real screen to score.
        return GradingResult(
            grader: identifier,
            passed: true,
            duration: start.duration(to: .now),
            summary: "Design fidelity \(Int(measured)) of 100: \(body)",
            evidence: evidence,
            score: measured,
            measurements: measurements
        )
    }

    /// How alike the capture and the reference look, from the design model.
    static func look(
        _ capture: URL, _ reference: URL, ignoring regions: [String], zeroDistance: Double
    ) throws -> (fidelity: Double, distance: Double, zero: Double) {
        let distance = try DesignLook.distances(reference: reference, captures: [capture], ignoring: regions)[0]
        return (DesignLook.score(distance: distance, zeroDistance: zeroDistance), distance, zeroDistance)
    }

    /// The handed-over device's share and the mean of the rest.
    static func combine(primary: Double, variants: [Double]) -> Double {
        guard !variants.isEmpty else { return primary }
        let share = DesignGraderConfiguration.primaryShare
        return share * primary + (1 - share) * variants.reduce(0, +) / Double(variants.count)
    }

    /// The design's texts that appear nowhere in what the screen reads out.
    /// Matching ignores case and all whitespace, so a label that combines
    /// two texts, wraps one, or spaces its letters out still counts: the
    /// check is that the text is text and not a picture of it. Characters that look the same
    /// on screen count as the same: a minus sign or a dash for a hyphen,
    /// curly quotes for straight ones, an ellipsis for three full stops.
    static func missingTexts(_ texts: [String], in screen: String) -> [String] {
        let lookAlikes: [Character: String] = [
            "\u{2212}": "-", "\u{2010}": "-", "\u{2011}": "-", "\u{2012}": "-", "\u{2013}": "-",
            "\u{2014}": "-", "\u{FE63}": "-", "\u{FF0D}": "-",
            "\u{2018}": "'", "\u{2019}": "'", "\u{201C}": "\"", "\u{201D}": "\"",
            "\u{2026}": "...", "\u{00A0}": " ", "\u{202F}": " ", "\u{2009}": " ",
            "\u{2022}": "\u{00B7}", "\u{2219}": "\u{00B7}", "\u{22C5}": "\u{00B7}",
        ]
        func normal(_ text: String) -> String {
            String(text.lowercased().flatMap { lookAlikes[$0] ?? String($0) })
                .filter { !$0.isWhitespace }
        }
        let haystack = normal(screen)
        return texts.filter { !haystack.contains(normal($0)) }
    }

    /// Compiler warnings: reported, never scored.
    static func measurements(buildOutput: String, workspace: URL) -> [String: Double] {
        var warnings = Set<String>()
        for line in buildOutput.split(separator: "\n") where line.contains(" warning: ") {
            warnings.insert(String(line))
        }
        return ["compiler_warnings": Double(warnings.count)]
    }

    /// The withheld picture for a variant. It lives outside every checkout the
    /// agent can read, beside the reference solutions.
    static func withheldReference(_ path: String, task: BenchmarkTask) throws -> URL {
        let fixture = URL(fileURLWithPath: task.repository.url).lastPathComponent
        let root = ProcessInfo.processInfo.environment["APPLEBENCH_WITHHELD_DIR"].map { URL(fileURLWithPath: $0) }
            ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent(".applebench/withheld", isDirectory: true)
        let url = root.appendingPathComponent(fixture).appendingPathComponent(path)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw BenchmarkFailure.infrastructureFailure(
                "The withheld design reference \(fixture)/\(path) is missing; run prepare-fixtures"
            )
        }
        return url
    }

    /// Everything the screen reads out, as one string.
    private func readText(udid: String, context: GradingContext) async throws -> String {
        let result = try await context.runRecorded(
            ProcessCommand(executable: "flowdeck", arguments: ["ui", "simulator", "screen", "-S", udid, "--json"]),
            timeout: .seconds(180)
        )
        guard result.exitCode == 0,
              let document = try? JSONSerialization.jsonObject(with: Data(result.standardOutput.utf8)),
              let wrapped = try? JSONSerialization.data(withJSONObject: ["final": document, "steps": []]),
              let snapshot = try? UIFlowBatchResponse(json: wrapped).snapshot
        else {
            throw BenchmarkFailure.infrastructureFailure("Could not read the screen's accessibility tree")
        }
        try? result.standardOutput.write(
            to: context.artifactsDirectoryURL.appendingPathComponent("design-screen.json"),
            atomically: true, encoding: .utf8
        )
        return snapshot.elements.flatMap { [$0.label, $0.value] }.compactMap { $0 }.joined(separator: "\n")
    }

    /// The first image in the bundle at least half the screen in both
    /// dimensions, loose or inside the compiled asset catalog.
    static func screenSizedImage(
        in appURL: URL, screen: (width: Int, height: Int), context: GradingContext
    ) async -> String? {
        func tooLarge(_ width: Int, _ height: Int) -> Bool {
            width * 2 >= screen.width && height * 2 >= screen.height
        }
        let extensions: Set<String> = ["png", "jpg", "jpeg", "heic", "gif", "webp", "tiff", "bmp", "pdf"]
        let (catalogs, loose) = bundleImages(in: appURL, extensions: extensions)
        for file in loose {
            guard let bitmap = try? DesignFidelity.load(file) else { continue }
            if tooLarge(bitmap.width, bitmap.height) { return file.lastPathComponent }
        }
        for catalog in catalogs {
            guard let result = try? await context.runRecorded(
                ProcessCommand(executable: "/usr/bin/xcrun", arguments: ["assetutil", "--info", catalog.path]),
                timeout: .seconds(60)
            ), let entries = try? JSONSerialization.jsonObject(with: Data(result.standardOutput.utf8)) as? [[String: Any]]
            else { continue }
            for entry in entries {
                guard let width = entry["PixelWidth"] as? Int, let height = entry["PixelHeight"] as? Int else { continue }
                if tooLarge(width, height) { return (entry["Name"] as? String) ?? catalog.lastPathComponent }
            }
        }
        return nil
    }

    private static func bundleImages(in appURL: URL, extensions: Set<String>) -> (catalogs: [URL], loose: [URL]) {
        var catalogs: [URL] = [], loose: [URL] = []
        guard let files = FileManager.default.enumerator(at: appURL, includingPropertiesForKeys: nil) else {
            return ([], [])
        }
        for case let file as URL in files {
            if file.pathExtension == "car" {
                catalogs.append(file)
            } else if extensions.contains(file.pathExtension.lowercased()) {
                loose.append(file)
            }
        }
        return (catalogs, loose)
    }

    /// Captures the app on a fresh simulator of another device type, on the
    /// run simulator's runtime. Returns why not, when it could not.
    private func captureVariant(
        on device: String, like udid: String, appURL: URL, to url: URL, context: GradingContext
    ) async throws -> String? {
        func simctl(_ arguments: [String], timeout: Int = 300) async throws -> ProcessExecutionResult {
            try await context.runRecorded(
                ProcessCommand(executable: "/usr/bin/xcrun", arguments: ["simctl"] + arguments),
                timeout: .seconds(timeout)
            )
        }
        let listing = try await simctl(["list", "devices", "--json"])
        guard let root = try? JSONSerialization.jsonObject(with: Data(listing.standardOutput.utf8)) as? [String: Any],
              let devices = root["devices"] as? [String: [[String: Any]]],
              let runtime = devices.first(where: { $0.value.contains { $0["udid"] as? String == udid } })?.key
        else {
            throw BenchmarkFailure.infrastructureFailure("Could not find the run simulator's runtime")
        }
        let type = "com.apple.CoreSimulator.SimDeviceType." + device.replacingOccurrences(of: " ", with: "-")
        let created = try await simctl(
            ["create", "\(SimulatorManager.deviceNamePrefix)\(context.runID)-design", type, runtime]
        )
        let variant = created.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard created.exitCode == 0, !variant.isEmpty else {
            throw BenchmarkFailure.infrastructureFailure("Could not create a \(device) simulator")
        }
        do {
            let booted = try await simctl(["bootstatus", variant, "-b"], timeout: 600)
            guard booted.exitCode == 0 else {
                throw BenchmarkFailure.infrastructureFailure("The \(device) simulator did not boot")
            }
            _ = try await simctl(["ui", variant, "appearance", "light"])
            try await simulatorManager.install(udid: variant, appURL: appURL)
            let failure: String?
            if let pid = try? await simulatorManager.launch(
                udid: variant, bundleIdentifier: configuration.bundleIdentifier
            ) {
                // A simulator on its first launch takes longer to settle.
                try? await Task.sleep(for: .seconds(configuration.settleSeconds + 3))
                if simulatorManager.isProcessAlive(pid) {
                    try await simulatorManager.screenshot(udid: variant, to: url)
                    failure = nil
                } else {
                    failure = "the app exited after launch"
                }
            } else {
                failure = "the app failed to launch"
            }
            await simulatorManager.delete(udid: variant)
            return failure
        } catch {
            await simulatorManager.delete(udid: variant)
            throw error
        }
    }

    static func format(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}
