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
        let launchFailure: String? = try await applier.withState(Self.captureState) {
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
            await simulatorManager.terminate(udid: udid, bundleIdentifier: configuration.bundleIdentifier)
            return nil
        }
        if let launchFailure {
            return GradingResult(
                grader: identifier,
                passed: false,
                duration: start.duration(to: .now),
                summary: launchFailure,
                evidence: [buildLog],
                score: 0
            )
        }

        let capture = try DesignFidelity.load(captureURL)
        // The reference is brought to the capture's size, never the other way
        // round: the capture is the device's real pixels.
        let reference = try DesignFidelity.load(
            referenceURL, size: (capture.width, capture.height)
        )
        let score = DesignFidelity.score(candidate: capture, reference: reference)

        let captureArtifact = Artifact(name: "design-capture.png", path: "logs/design-capture.png")
        await context.recorder.record(
            .artifactCreated, payload: .object(["path": .string(captureArtifact.path)])
        )
        let levels = "pixel match \(Self.format(score.pixelMatch)), "
            + "layout match \(Self.format(score.layoutMatch))"
        let passed = score.fidelity >= configuration.minScore
        return GradingResult(
            grader: identifier,
            passed: passed,
            duration: start.duration(to: .now),
            summary: "Design fidelity \(Self.format(score.fidelity)) of 100 (\(levels)); "
                + "the pass mark is \(Self.format(configuration.minScore))",
            evidence: [buildLog, captureArtifact],
            score: score.fidelity
        )
    }

    static func format(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}
