import Foundation
import Testing
@testable import AppleBenchCore

// MARK: - Fakes

struct FakeEnvironment: BenchmarkEnvironment {
    var failValidation: String?
    var runtimes: [SimulatorRuntime] = []
    var deviceTypes: [SimulatorDeviceType] = []

    func snapshot() async throws -> EnvironmentSnapshot {
        EnvironmentSnapshot(
            macosVersion: "26.5",
            architecture: "arm64",
            xcodePath: "/Applications/Xcode.app/Contents/Developer",
            xcodeVersion: "27.0",
            xcodeBuildNumber: "27A0000",
            runtimes: runtimes,
            deviceTypes: deviceTypes
        )
    }

    func validate(task: BenchmarkTask, against snapshot: EnvironmentSnapshot) throws {
        if let failValidation {
            throw BenchmarkFailure.environmentUnavailable(failValidation)
        }
    }
}

struct FakeGrader: Grader {
    var identifier = "fake-grader"
    var passed = true
    var error: (any Error)?

    func grade(task: BenchmarkTask, context: GradingContext) async throws -> GradingResult {
        if let error { throw error }
        return GradingResult(
            grader: identifier,
            passed: passed,
            duration: .milliseconds(5),
            summary: passed ? "ok" : "not ok"
        )
    }
}

/// A `ProcessRunning` standing in for `xcrun simctl`, so a runner test can
/// exercise simulator provisioning without a device.
final class SimctlStub: ProcessRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var commands: [[String]] = []
    let udid = "5B1E6C1A-0000-4000-8000-AAAABBBBCCCC"

    var recorded: [[String]] { lock.withLock { commands } }

    func run(
        _ command: ProcessCommand,
        timeout: Duration?,
        outputHandler: (@Sendable (ProcessOutputStream, String) -> Void)?
    ) async throws -> ProcessExecutionResult {
        let arguments = command.arguments
        lock.withLock { commands.append(arguments) }
        var output = ""
        if arguments.contains("create") {
            output = udid
        } else if arguments.contains("list") {
            output = "{\"devices\": {}}"
        } else if arguments.contains("log") {
            output = "notificationSourcesDidInstall: 99 sources, initialLoad=1"
        }
        return ProcessExecutionResult(
            exitCode: 0,
            standardOutput: output,
            standardError: "",
            duration: .milliseconds(1),
            timedOut: false
        )
    }
}

struct ScriptedAdapter: AgentAdapter {
    var identifier = "scripted"
    var telemetry = AgentTelemetryCapability.plainText
    var prepareError: BenchmarkFailure?
    var terminationReason = AgentTerminationReason.completed
    var reportedFailure: AgentReportedFailure?
    var edit: @Sendable (RunContext) throws -> Void = { _ in }

    func prepare(context: RunContext) async throws {
        if let prepareError { throw prepareError }
    }

    func run(task: BenchmarkTask, context: RunContext, recorder: EventRecorder) async throws -> AgentRunResult {
        try edit(context)
        await recorder.record(.agentOutput, payload: .object(["text": .string("worked")]))
        return AgentRunResult(
            metadata: AgentMetadata(agent: identifier, model: context.model),
            terminationReason: terminationReason,
            exitCode: terminationReason == .completed ? 0 : nil,
            usage: AgentUsage(inputTokens: 10, outputTokens: 20, totalTokens: 30),
            startupFailure: reportedFailure
        )
    }

    func cleanup(context: RunContext) async {}
}

private struct IntegerUsageParser: AgentOutputParser {
    func parse(line: String) -> ParsedAgentEvent? {
        guard let tokens = Int(line) else { return nil }
        return ParsedAgentEvent(
            kind: .usage,
            payload: .object([:]),
            usage: AgentUsage(totalTokens: tokens)
        )
    }
}

private struct HangingAdapter: AgentAdapter {
    let identifier = "hanging"
    let telemetry = AgentTelemetryCapability.structured

    func prepare(context: RunContext) async throws {}

    func run(
        task: BenchmarkTask,
        context: RunContext,
        recorder: EventRecorder
    ) async throws -> AgentRunResult {
        context.agentProgress.observe("17\n23\n", parser: IntegerUsageParser())
        try await Task.sleep(for: .seconds(3_600))
        return AgentRunResult(
            metadata: AgentMetadata(agent: identifier, model: context.model),
            terminationReason: .completed
        )
    }

    func cleanup(context: RunContext) async {}
}

private final class StartupFailureCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var remainingFailures: Int
    private var recordedRunIDs: [String] = []

    init(failures: Int) {
        remainingFailures = failures
    }

    func nextShouldFail(runID: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        recordedRunIDs.append(runID)
        guard remainingFailures > 0 else { return false }
        remainingFailures -= 1
        return true
    }

    var runIDs: [String] {
        lock.lock()
        defer { lock.unlock() }
        return recordedRunIDs
    }
}

private struct FlakyStartupAdapter: AgentAdapter {
    let identifier = "flaky-startup"
    let telemetry = AgentTelemetryCapability.plainText
    let counter: StartupFailureCounter
    var startupFailure: AgentReportedFailure?

    init(counter: StartupFailureCounter, startupFailure: AgentReportedFailure? = nil) {
        self.counter = counter
        self.startupFailure = startupFailure
    }

    func prepare(context: RunContext) async throws {}

    func run(task: BenchmarkTask, context: RunContext, recorder: EventRecorder) async throws -> AgentRunResult {
        if counter.nextShouldFail(runID: context.runID) {
            return AgentRunResult(
                metadata: AgentMetadata(agent: identifier, model: context.model),
                terminationReason: .failed,
                exitCode: 1,
                startupFailure: startupFailure
            )
        }
        await recorder.record(.agentOutput, payload: .object(["text": .string("worked")]))
        return AgentRunResult(
            metadata: AgentMetadata(agent: identifier, model: context.model),
            terminationReason: .completed,
            exitCode: 0
        )
    }

    func cleanup(context: RunContext) async {}
}

private struct StartupRetryNotice: Equatable {
    var task: String
    var agent: String
    var nextAttempt: Int
    var totalAttempts: Int
    var delaySeconds: Int
}

private final class StartupRetryTrace: @unchecked Sendable {
    private let lock = NSLock()
    private var recordedNotices: [StartupRetryNotice] = []
    private var recordedDelays: [Duration] = []
    private var recordedAbandonmentReasons: [String] = []
    private var recordedStopReasons: [String] = []
    private var recordedErrors: [String] = []

    func record(_ progress: RunCoordinator.SuiteProgress) {
        lock.lock()
        defer { lock.unlock() }

        switch progress {
        case let .agentStartupRetry(
            task, agent, nextAttempt, totalAttempts, delaySeconds, _
        ):
            recordedNotices.append(StartupRetryNotice(
                task: task,
                agent: agent,
                nextAttempt: nextAttempt,
                totalAttempts: totalAttempts,
                delaySeconds: delaySeconds
            ))
        case .suiteAbandoned(let reason):
            recordedAbandonmentReasons.append(reason)
        case .suiteStopped(let reason):
            recordedStopReasons.append(reason)
        case .taskErrored(_, _, let error):
            recordedErrors.append(error)
        case .taskStarted, .taskFinished:
            break
        }
    }

    func recordDelay(_ delay: Duration) {
        lock.lock()
        recordedDelays.append(delay)
        lock.unlock()
    }

    var notices: [StartupRetryNotice] {
        lock.lock()
        defer { lock.unlock() }
        return recordedNotices
    }

    var delays: [Duration] {
        lock.lock()
        defer { lock.unlock() }
        return recordedDelays
    }

    var abandonmentReasons: [String] {
        lock.lock()
        defer { lock.unlock() }
        return recordedAbandonmentReasons
    }

    var stopReasons: [String] {
        lock.lock()
        defer { lock.unlock() }
        return recordedStopReasons
    }

    var errors: [String] {
        lock.lock()
        defer { lock.unlock() }
        return recordedErrors
    }
}

// MARK: - Harness

struct RunnerHarness {
    let repoURL: URL
    let runsRoot: URL
    let task: BenchmarkTask

    static func make() async throws -> RunnerHarness {
        let runner = ProcessRunner()
        let repoURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("applebench-runner-repo-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: repoURL, withIntermediateDirectories: true)
        try "let a = 1\n".write(to: repoURL.appendingPathComponent("App.swift"), atomically: true, encoding: .utf8)
        for arguments in [["init", "-q"], ["add", "-A"], ["commit", "-qm", "seed"]] {
            let result = try await runner.run(ProcessCommand(
                executable: "/usr/bin/git",
                arguments: arguments,
                workingDirectory: repoURL,
                environment: [
                    "PATH": "/usr/bin:/bin",
                    "GIT_AUTHOR_NAME": "T", "GIT_AUTHOR_EMAIL": "t@t",
                    "GIT_COMMITTER_NAME": "T", "GIT_COMMITTER_EMAIL": "t@t",
                ]
            ))
            precondition(result.exitCode == 0, result.standardError)
        }

        let runsRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("applebench-runner-runs-\(UUID().uuidString)", isDirectory: true)

        let task = BenchmarkTask(
            id: "unit-001",
            title: "Unit test task",
            category: .tests,
            difficulty: 2,
            repository: RepositorySpecification(url: repoURL.path, commit: "HEAD"),
            prompt: "Fix it.",
            environment: EnvironmentRequirements(platform: .ios),
            limits: RunLimits(timeoutSeconds: 60),
            graders: [.file(FileGraderConfiguration(assertions: [FileAssertion(path: "App.swift", exists: true)]))],
            tags: ["unit"]
        )
        return RunnerHarness(repoURL: repoURL, runsRoot: runsRoot, task: task)
    }

    func makeRunner(
        grader: FakeGrader = FakeGrader(),
        timeoutBackstopSlack: Duration = .seconds(30)
    ) -> BenchmarkRunner {
        var registry = GraderRegistry()
        registry.register { _ in grader }
        return BenchmarkRunner(
            environment: FakeEnvironment(),
            workspaceManager: WorkspaceManager(),
            simulatorManager: SimulatorManager(),
            processRunner: ProcessRunner(),
            graderRegistry: registry,
            timeoutBackstopSlack: timeoutBackstopSlack
        )
    }

    var options: RunnerOptions {
        RunnerOptions(model: "test-model", keepWorkspace: false, runsRoot: runsRoot)
    }

    func cleanUp() {
        try? FileManager.default.removeItem(at: repoURL)
        try? FileManager.default.removeItem(at: runsRoot)
    }
}

final class GraderRequests: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [GraderType] = []
    func append(_ type: GraderType) { lock.withLock { recorded.append(type) } }
    var types: [GraderType] { lock.withLock { recorded } }
}

// MARK: - Tests

@Suite("Benchmark runner orchestration", .serialized)
/// Captures the environment an adapter was handed, across the concurrency
/// boundary the runner puts between the test and the agent phase.
final class AgentEnvironmentBox: @unchecked Sendable {
    private let lock = NSLock()
    private var captured: [String: String] = [:]

    func record(_ environment: [String: String]) {
        lock.withLock { captured = environment }
    }

    var value: [String: String] { lock.withLock { captured } }
}

private extension BenchmarkTask {
    /// The same task, asking for a simulator.
    func withSimulator(_ requirement: SimulatorRequirement) -> BenchmarkTask {
        BenchmarkTask(
            id: id,
            title: title,
            category: category,
            difficulty: difficulty,
            repository: repository,
            prompt: prompt,
            environment: EnvironmentRequirements(platform: environment.platform, simulator: requirement),
            limits: limits,
            graders: graders,
            tags: tags
        )
    }
}

struct BenchmarkRunnerTests {
    @Test("The simulator the task asks for is created before the agent runs, and the agent is told which one")
    func agentReceivesTheTaskSimulator() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }
        let task = harness.task.withSimulator(SimulatorRequirement(device: "iPhone 17", runtime: "iOS 26.5"))
        let simctl = SimctlStub()
        let runner = BenchmarkRunner(
            environment: FakeEnvironment(
                runtimes: [SimulatorRuntime(
                    name: "iOS 26.5",
                    identifier: "com.apple.CoreSimulator.SimRuntime.iOS-26-5",
                    version: "26.5",
                    isAvailable: true
                )],
                deviceTypes: [SimulatorDeviceType(
                    name: "iPhone 17",
                    identifier: "com.apple.CoreSimulator.SimDeviceType.iPhone-17"
                )]
            ),
            workspaceManager: WorkspaceManager(),
            simulatorManager: SimulatorManager(processRunner: simctl),
            processRunner: ProcessRunner(),
            graderRegistry: {
                var registry = GraderRegistry()
                registry.register { specification in FakeGrader(identifier: specification.type.rawValue) }
                return registry
            }()
        )
        let seen = AgentEnvironmentBox()
        let adapter = ScriptedAdapter(edit: { context in
            seen.record(context.agentEnvironment())
        })

        _ = try await runner.run(task: task, adapter: adapter, options: harness.options)

        #expect(seen.value["APPLEBENCH_SIMULATOR_UDID"] == simctl.udid)
        #expect(seen.value["APPLEBENCH_SIMULATOR_NAME"]?.hasPrefix("AppleBench-") == true)
        #expect(seen.value["APPLEBENCH_SIMULATOR_DEVICE"] == "iPhone 17")
        #expect(seen.value["APPLEBENCH_SIMULATOR_RUNTIME"] == "iOS 26.5")
        // One device for the whole run: created for the agent, wiped before
        // grading rather than replaced, so grading judges the same device the
        // agent was given.
        #expect(simctl.recorded.filter { $0.contains("create") }.count == 1)
        #expect(simctl.recorded.contains { $0.contains("erase") })
    }

    @Test("Every run is checked for reads of protected benchmark material, even without a trajectory grader")
    func integrityCheckRunsOnEveryTask() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }
        let requested = GraderRequests()
        var registry = GraderRegistry()
        registry.register { specification in
            requested.append(specification.type)
            return FakeGrader(identifier: specification.type.rawValue)
        }
        let runner = BenchmarkRunner(
            environment: FakeEnvironment(),
            workspaceManager: WorkspaceManager(),
            simulatorManager: SimulatorManager(),
            processRunner: ProcessRunner(),
            graderRegistry: registry
        )

        let result = try await runner.run(task: harness.task, adapter: ScriptedAdapter(), options: harness.options)

        #expect(requested.types == [.file, .trajectory])
        #expect(result.graders.map(\.name) == ["file", "trajectory"])
    }

    @Test("A task that already has a trajectory grader is not checked twice")
    func integrityCheckIsNotDuplicated() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }
        let requested = GraderRequests()
        var registry = GraderRegistry()
        registry.register { specification in
            requested.append(specification.type)
            return FakeGrader(identifier: specification.type.rawValue)
        }
        let runner = BenchmarkRunner(
            environment: FakeEnvironment(),
            workspaceManager: WorkspaceManager(),
            simulatorManager: SimulatorManager(),
            processRunner: ProcessRunner(),
            graderRegistry: registry
        )
        var task = harness.task
        task.graders = [.trajectory(TrajectoryGraderConfiguration()), .file(FileGraderConfiguration(assertions: []))]

        _ = try await runner.run(task: task, adapter: ScriptedAdapter(), options: harness.options)

        #expect(requested.types == [.trajectory, .file])
    }

    @Test("A full run produces result.json, events.jsonl, and a diff")
    func fullRun() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        let adapter = ScriptedAdapter(edit: { context in
            try "let a = 2\n".write(
                to: context.workspaceURL.appendingPathComponent("App.swift"),
                atomically: true, encoding: .utf8
            )
        })
        let result = try await harness.makeRunner().run(
            task: harness.task,
            adapter: adapter,
            options: harness.options
        )

        #expect(result.result.passed)
        #expect(result.result.agentTermination == .completed)
        #expect(result.task == "unit-001")
        #expect(result.tags == ["unit"])
        #expect(result.category == .tests)
        #expect(result.difficulty == 2)
        #expect(result.agent.model == "test-model")
        #expect(result.usage.totalTokens == 30)
        #expect(result.git.filesChanged == 1)
        #expect(result.git.insertions == 1)
        #expect(result.git.deletions == 1)
        #expect(result.metrics?.agentOutputChunks == 1)

        let runDirectory = harness.runsRoot.appendingPathComponent(result.runID)
        #expect(FileManager.default.fileExists(atPath: runDirectory.appendingPathComponent("result.json").path))
        #expect(FileManager.default.fileExists(atPath: runDirectory.appendingPathComponent("events.jsonl").path))
        #expect(FileManager.default.fileExists(atPath: runDirectory.appendingPathComponent("diff.patch").path))
        #expect(FileManager.default.fileExists(atPath: runDirectory.appendingPathComponent("metadata.json").path))
        // Workspace removed because keepWorkspace is false.
        #expect(!FileManager.default.fileExists(atPath: runDirectory.appendingPathComponent("workspace").path))

        let onDisk = try BenchmarkRunResult.read(from: runDirectory.appendingPathComponent("result.json"))
        #expect(onDisk == result)
    }

    @Test("Evaluator metadata is not on disk while the agent runs")
    func hermeticAgentPhase() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        // The scripted "agent" checks its surroundings: nothing in the run
        // directory may describe how the run will be graded.
        let adapter = ScriptedAdapter(edit: { context in
            let metadataPath = context.runDirectoryURL.appendingPathComponent("metadata.json").path
            if FileManager.default.fileExists(atPath: metadataPath) {
                throw BenchmarkFailure.infrastructureFailure("agent can see evaluator metadata")
            }
        })
        let result = try await harness.makeRunner().run(
            task: harness.task,
            adapter: adapter,
            options: harness.options
        )
        #expect(result.result.passed)

        // After the run, metadata exists for reproducibility.
        let metadataURL = harness.runsRoot
            .appendingPathComponent(result.runID)
            .appendingPathComponent("metadata.json")
        #expect(FileManager.default.fileExists(atPath: metadataURL.path))
    }

    @Test("keep-workspace preserves the checkout")
    func keepWorkspace() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        var options = harness.options
        options.keepWorkspace = true
        let result = try await harness.makeRunner().run(
            task: harness.task,
            adapter: ScriptedAdapter(),
            options: options
        )
        let workspace = harness.runsRoot
            .appendingPathComponent(result.runID)
            .appendingPathComponent("workspace")
        #expect(FileManager.default.fileExists(atPath: workspace.path))
    }

    @Test("A failing grader is a FAIL verdict, not an error")
    func failingGrader() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        let result = try await harness.makeRunner(grader: FakeGrader(passed: false)).run(
            task: harness.task,
            adapter: ScriptedAdapter(),
            options: harness.options
        )
        #expect(!result.result.passed)
        #expect(result.graders.first?.passed == false)
    }

    @Test("A grader that cannot execute is an infrastructure failure")
    func throwingGrader() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        struct Boom: Error {}
        await #expect(throws: BenchmarkFailure.self) {
            _ = try await harness.makeRunner(grader: FakeGrader(error: Boom())).run(
                task: harness.task,
                adapter: ScriptedAdapter(),
                options: harness.options
            )
        }
    }

    @Test("Agent timeout is recorded while grading still runs")
    func timeoutStillGrades() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        let result = try await harness.makeRunner().run(
            task: harness.task,
            adapter: ScriptedAdapter(terminationReason: .timeout),
            options: harness.options
        )
        // Both facts recorded, never collapsed: the agent timed out AND the
        // final workspace passed grading.
        #expect(result.result.agentTermination == .timeout)
        #expect(result.result.passed)
    }

    @Test("The timeout backstop preserves requested effort and observed usage")
    func timeoutBackstopPreservesMetadataAndUsage() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }
        var task = harness.task
        task.limits = RunLimits(timeoutSeconds: 0)
        var options = harness.options
        options.effort = "max"

        let result = try await harness.makeRunner(timeoutBackstopSlack: .milliseconds(100)).run(
            task: task,
            adapter: HangingAdapter(),
            options: options
        )

        #expect(result.result.agentTermination == .timeout)
        #expect(result.agent.effort == "max")
        #expect(result.usage.totalTokens == 40)
    }

    @Test("Adapter prepare failures surface as agent launch failures")
    func prepareFailure() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        await #expect(throws: BenchmarkFailure.self) {
            _ = try await harness.makeRunner().run(
                task: harness.task,
                adapter: ScriptedAdapter(prepareError: .agentLaunchFailure("codex not installed")),
                options: harness.options
            )
        }
    }

    @Test("Environment validation failures abort before the agent starts")
    func environmentFailure() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        var registry = GraderRegistry()
        registry.register { _ in FakeGrader() }
        let runner = BenchmarkRunner(
            environment: FakeEnvironment(failValidation: "Xcode 27.0 required"),
            workspaceManager: WorkspaceManager(),
            simulatorManager: SimulatorManager(),
            processRunner: ProcessRunner(),
            graderRegistry: registry
        )
        await #expect(throws: BenchmarkFailure.self) {
            _ = try await runner.run(
                task: harness.task,
                adapter: ScriptedAdapter(),
                options: harness.options
            )
        }
    }

    @Test("Tasks without graders are rejected at run time")
    func noGraders() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        var task = harness.task
        task.graders = []
        await #expect(throws: BenchmarkFailure.self) {
            _ = try await harness.makeRunner().run(
                task: task,
                adapter: ScriptedAdapter(),
                options: harness.options
            )
        }
    }
}

@Suite("Suite coordination", .serialized)
struct RunCoordinatorTests {
    @Test("Retries an agent in distinct runs with visible bounded backoff")
    func retriesAgentStartupFailure() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }
        let counter = StartupFailureCounter(failures: 3)
        let trace = StartupRetryTrace()

        let coordinator = RunCoordinator(
            runner: harness.makeRunner(),
            sleepBeforeAgentStartupRetry: { delay in trace.recordDelay(delay) }
        )
        let report = await coordinator.runSuite(
            suite: BenchmarkSuite(id: "unit", name: "Unit", tasks: ["unit-001"]),
            tasks: [harness.task],
            entries: [.init(adapter: FlakyStartupAdapter(counter: counter))],
            runs: 1,
            options: harness.options,
            progress: { trace.record($0) }
        )

        #expect(counter.runIDs.count == 4)
        #expect(Set(counter.runIDs).count == 4)
        #expect(trace.notices == [
            StartupRetryNotice(
                task: "unit-001", agent: "flaky-startup",
                nextAttempt: 2, totalAttempts: 4, delaySeconds: 1
            ),
            StartupRetryNotice(
                task: "unit-001", agent: "flaky-startup",
                nextAttempt: 3, totalAttempts: 4, delaySeconds: 2
            ),
            StartupRetryNotice(
                task: "unit-001", agent: "flaky-startup",
                nextAttempt: 4, totalAttempts: 4, delaySeconds: 4
            ),
        ])
        #expect(trace.delays == [.seconds(1), .seconds(2), .seconds(4)])
        #expect(report.agents.first?.passed == 1)
        #expect(report.agents.first?.errored == 0)
    }

    @Test("Abandons without a score after all startup attempts fail")
    func abandonsAfterStartupRetriesExhausted() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }
        let counter = StartupFailureCounter(failures: 4)
        let trace = StartupRetryTrace()

        let coordinator = RunCoordinator(
            runner: harness.makeRunner(),
            sleepBeforeAgentStartupRetry: { delay in trace.recordDelay(delay) }
        )
        let report = await coordinator.runSuite(
            suite: BenchmarkSuite(id: "unit", name: "Unit", tasks: ["unit-001"]),
            tasks: [harness.task],
            entries: [.init(adapter: FlakyStartupAdapter(counter: counter))],
            runs: 1,
            options: harness.options,
            progress: { trace.record($0) }
        )

        #expect(counter.runIDs.count == 4)
        #expect(Set(counter.runIDs).count == 4)
        #expect(trace.notices.map(\.nextAttempt) == [2, 3, 4])
        #expect(trace.delays == [.seconds(1), .seconds(2), .seconds(4)])
        #expect(trace.abandonmentReasons.count == 1)
        #expect(trace.abandonmentReasons.first?.contains("unit-001 after 4 attempts") == true)
        #expect(trace.errors.count == 1)
        #expect(report.agents.first?.attempted == 0)
        #expect(report.agents.first?.errored == 1)
        #expect(report.results.isEmpty)
    }

    @Test("A non-retryable provider rejection stops after one attempt with its real reason")
    func nonRetryableStartupFailureStopsImmediately() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }
        let counter = StartupFailureCounter(failures: 4)
        let trace = StartupRetryTrace()

        let coordinator = RunCoordinator(
            runner: harness.makeRunner(),
            sleepBeforeAgentStartupRetry: { delay in trace.recordDelay(delay) }
        )
        let report = await coordinator.runSuite(
            suite: BenchmarkSuite(id: "unit", name: "Unit", tasks: ["unit-001"]),
            tasks: [harness.task],
            entries: [.init(adapter: FlakyStartupAdapter(
                counter: counter,
                startupFailure: AgentReportedFailure(
                    message: "User not found.",
                    statusCode: 401,
                    isRetryable: false
                )
            ))],
            runs: 1,
            options: harness.options,
            progress: { trace.record($0) }
        )

        #expect(counter.runIDs.count == 1)
        #expect(trace.notices.isEmpty)
        #expect(trace.delays.isEmpty)
        #expect(trace.abandonmentReasons.first?.contains("after 1 attempt") == true)
        #expect(trace.abandonmentReasons.first?.contains("User not found. (HTTP 401)") == true)
        #expect(trace.errors.first?.contains("User not found. (HTTP 401)") == true)
        #expect(report.agents.first?.attempted == 0)
        #expect(report.agents.first?.errored == 1)
    }

    @Test("A provider that cuts off a working agent over credits stops the suite without a result")
    func providerCutOffMidRunIsInfrastructure() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }
        let trace = StartupRetryTrace()

        let report = await RunCoordinator(runner: harness.makeRunner()).runSuite(
            suite: BenchmarkSuite(id: "unit", name: "Unit", tasks: ["unit-001"]),
            tasks: [harness.task],
            entries: [.init(adapter: ScriptedAdapter(
                terminationReason: .failed,
                reportedFailure: AgentReportedFailure(
                    message: "This request would exceed your available credits.",
                    statusCode: 402,
                    isRetryable: false
                )
            ))],
            runs: 1,
            options: harness.options,
            progress: trace.record
        )

        #expect(report.results.isEmpty)
        #expect(report.agents.first?.errored == 1)
        #expect(trace.stopReasons.first?.contains("(HTTP 402)") == true)
    }

    @Test("A request the model itself got wrong mid-run is still graded as its result")
    func modelSideRequestErrorIsGraded() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        let report = await RunCoordinator(runner: harness.makeRunner()).runSuite(
            suite: BenchmarkSuite(id: "unit", name: "Unit", tasks: ["unit-001"]),
            tasks: [harness.task],
            entries: [.init(adapter: ScriptedAdapter(
                terminationReason: .failed,
                reportedFailure: AgentReportedFailure(
                    message: "Prompt is too long for the context window.",
                    statusCode: 400,
                    isRetryable: false
                )
            ))],
            runs: 1,
            options: harness.options
        )

        #expect(report.results.count == 1)
        #expect(report.agents.first?.errored == 0)
    }

    @Test("Aggregates completion across repeated runs")
    func aggregation() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        let coordinator = RunCoordinator(runner: harness.makeRunner())
        let suite = BenchmarkSuite(id: "unit", name: "Unit", tasks: ["unit-001"])
        let report = await coordinator.runSuite(
            suite: suite,
            tasks: [harness.task],
            entries: [.init(adapter: ScriptedAdapter())],
            runs: 2,
            options: harness.options
        )

        #expect(report.agents.count == 1)
        let agent = try #require(report.agents.first)
        #expect(agent.attempted == 2)
        #expect(agent.passed == 2)
        #expect(agent.failed == 0)
        #expect(agent.errored == 0)
        #expect(agent.completionRate == 1.0)
        #expect(agent.medianDurationSeconds != nil)
        // ScriptedAdapter reports 30 tokens per run; raw sums surface them.
        #expect(agent.totalTokens == 60)
        #expect(report.results.count == 2)
    }

    @Test("Infrastructure errors abort the suite before another task or agent starts")
    func erroringAgent() async throws {
        let harness = try await RunnerHarness.make()
        defer { harness.cleanUp() }

        let coordinator = RunCoordinator(runner: harness.makeRunner())
        var secondTask = harness.task
        secondTask.id = "unit-002"
        let suite = BenchmarkSuite(id: "unit", name: "Unit", tasks: ["unit-001", "unit-002"])
        let broken = ScriptedAdapter(
            identifier: "broken",
            prepareError: .agentLaunchFailure("missing binary")
        )
        let trace = StartupRetryTrace()
        let report = await coordinator.runSuite(
            suite: suite,
            tasks: [harness.task, secondTask],
            entries: [
                .init(adapter: broken, model: "model-a"),
                .init(adapter: ScriptedAdapter(), model: "model-b"),
            ],
            runs: 1,
            options: harness.options,
            progress: trace.record
        )

        #expect(report.agents.count == 1)
        #expect(report.agents[0].agent == "broken · model-a")
        #expect(report.agents[0].errored == 1)
        #expect(report.agents[0].attempted == 0)
        #expect(trace.stopReasons.count == 1)
        #expect(trace.stopReasons.first?.contains("unit-001") == true)
    }

    @Test("Median duration")
    func median() {
        #expect(RunCoordinator.median([]) == nil)
        #expect(RunCoordinator.median([3]) == 3)
        #expect(RunCoordinator.median([1, 9]) == 5)
        #expect(RunCoordinator.median([5, 1, 9]) == 5)
        #expect(RunCoordinator.median([4, 1, 9, 5]) == 4.5)
    }
}
