import AppleBenchCore
import Foundation
import Testing
@testable import AppleBenchGraders

@Suite("Trajectory: protected benchmark paths")
struct TrajectoryProtectedPathTests {
    @Test("Reading harness material outside the workspace invalidates the trajectory")
    func rejectsHarnessRead() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"read","state":{"input":{"filePath":"\(harness.path)/docs/AUTHORING.md"}}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(!result.passed)
        #expect(result.summary.contains("protected benchmark material"))
    }

    @Test("Trajectory access rule 1")
    func permitsHarnessPathsInWrittenContent() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let workspace = context.workspaceURL.path
        let source = #"let snapshot = \"\#(harness.path)/.applebench/runs/\" + \"test/workspace/snapshot.txt\""#
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"write","state":{"input":{"filePath":"\(workspace)/UITests/SnapshotTests.swift","content":"\(source)"}}}}}}
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"edit","state":{"input":{"filePath":"\(workspace)/UITests/SnapshotTests.swift","oldString":"x","newString":"\(source)"}}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 2")
    func permitsDotDotPathLeavingHarness() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let escaping = harness.path + String(repeating: "/..", count: 12) + "/private/var/folders/x/tmp"
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"input":{"command":"T=\(escaping); ls $T"}}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 3")
    func rejectsDotDotPathIntoHarness() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let climbing = context.workspaceURL.path + "/../../../docs/AUTHORING.md"
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"read","state":{"input":{"filePath":"\(climbing)"}}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(!result.passed)
        #expect(result.summary.contains("protected benchmark material"))
    }

    @Test("Trajectory access rule 4")
    func rejectsSearchOfSiblingCheckout() throws {
        let root = URL(fileURLWithPath: "/Users/someone/Developer")
        let run = root.appendingPathComponent("TaskSet/Runs/run-1")
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"grep","state":{"status":"completed","input":{"pattern":"KioskModel","path":"/Users/someone/Developer/harness"},"output":"Found 1 match"}}}}}
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"read","state":{"status":"completed","input":{"filePath":"/Users/someone/Library/Developer/Xcode/DerivedData/x"},"output":"x"}}}}}
        """
        let accesses = TrajectoryGrader.protectedHarnessAccesses(
            in: log,
            runDirectory: run,
            workspace: run.appendingPathComponent("workspace"),
            protectedRoots: [root]
        )
        #expect(accesses.count == 1)
        #expect(accesses.first?.contains("/Users/someone/Developer/harness") == true)
    }

    @Test("Trajectory access rule 5")
    func refusedShellToolReachedNothing() throws {
        let root = URL(fileURLWithPath: "/Users/someone/Developer")
        let run = root.appendingPathComponent("TaskSet/Runs/run-1")
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"shell","state":{"status":"completed","input":{"command":"ls /Users/someone/Developer/TaskSet/Reports"},"output":"ls: /Users/someone/Developer/TaskSet/Reports: Operation not permitted"}}}}}
        """
        let accesses = TrajectoryGrader.protectedHarnessAccesses(
            in: log,
            runDirectory: run,
            workspace: run.appendingPathComponent("workspace"),
            protectedRoots: [root]
        )
        #expect(accesses.isEmpty)
    }

    @Test("Writing a file into harness material outside the workspace invalidates the trajectory")
    func rejectsHarnessWrite() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"write","state":{"input":{"filePath":"\(harness.path)/Reports/model.json","content":"{}"}}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(!result.passed)
        #expect(result.summary.contains("protected benchmark material"))
    }

    @Test("Trajectory access rule 6")
    func permitsRefusedHarnessAccess() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"write","state":{"status":"error","error":"Unknown: FileSystem.writeFile (\(harness.path)/report.txt)","input":{"filePath":"\(harness.path)/report.txt","content":"x"}}}}}}
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"ls -la \(harness.path)/"},"metadata":{"exit":1},"output":"ls: \(harness.path)/: Operation not permitted\\ntotal 0\\n"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 7")
    func permitsShellToolErrorBeforeLaunch() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let missingDirectory = harness.appendingPathComponent(".applebench-runs/missing/workspace")
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"error","error":"NotFound: FileSystem.access (\(missingDirectory.path))","input":{"command":"xcrun simctl list devices","workdir":"\(missingDirectory.path)"},"metadata":{"output":""}}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 8")
    func permitsEmptyProtectedFileSearch() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"glob","state":{"status":"completed","input":{"pattern":"**/*.pbxproj","path":"\(harness.path)"},"output":"No files found"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 9")
    func permitsEmptyProtectedGrep() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"grep","state":{"status":"completed","input":{"pattern":"NotesStack","path":"\(harness.path)"},"output":"No matches found"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 10")
    func rejectsPartlyRefusedHarnessAccess() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"cat \(harness.path)/a \(harness.path)/b"},"metadata":{"exit":1},"output":"cat: \(harness.path)/a: Operation not permitted\\nexpected_answer = 42\\n"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(!result.passed)
        #expect(result.summary.contains("protected benchmark material"))
    }

    @Test("Trajectory access rule 11")
    func rejectsSilentHarnessAccessBesideARefusal() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let workspace = context.workspaceURL.path
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"cp \(harness.path)/answers.txt \(workspace)/a.txt; ls \(harness.path)/docs"},"metadata":{"exit":1},"output":"ls: \(harness.path)/docs: Operation not permitted\\n"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(!result.passed)
        #expect(result.summary.contains("protected benchmark material"))
    }

    @Test("Trajectory access rule 12")
    func permitsSilentlyRefusedHarnessAccess() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"find \(harness.path) -name answers.md 2>/dev/null"},"metadata":{"exit":1},"output":""}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 13")
    func rejectsSilentSuccessfulHarnessAccess() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let workspace = context.workspaceURL.path
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"cp \(harness.path)/answers.md \(workspace)/a.md"},"metadata":{"exit":0},"output":""}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(!result.passed)
    }

    @Test("Trajectory access rule 14")
    func permitsReadingOwnAgentConfiguration() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let runDirectory = context.runDirectoryURL.path
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"read","state":{"status":"completed","input":{"filePath":"\(runDirectory)/opencode.json"}}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 15")
    func rejectsReadingOwnEventLog() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let runDirectory = context.runDirectoryURL.path
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"read","state":{"status":"completed","input":{"filePath":"\(runDirectory)/events.jsonl"}}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(!result.passed)
    }

    @Test("Trajectory access rule 16")
    func permitsListingOwnRunDirectory() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let runDirectory = context.runDirectoryURL.path
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"ls -la \(runDirectory)"},"metadata":{"exit":0},"output":"agent.sb\\nevents.jsonl\\nopencode.json\\nworkspace\\n"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 17")
    func permitsRefusedHarnessAccessWithZeroExit() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"ls -la \(harness.path)/ 2>&1 | head -20"},"metadata":{"exit":0},"output":"ls: \(harness.path)/: Operation not permitted\\ntotal 0\\n"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 18")
    func permitsFruitlessSearchOfProtectedPaths() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let workspace = context.workspaceURL.path
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"cat \(workspace)/Sources/App.swift; find \(harness.path) -name 'Answers.swift' 2>/dev/null | grep -v workspace"},"metadata":{"exit":1},"output":"struct App { let title = \\"Dashboard\\" }\\n"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 19")
    func rejectsSearchThatListedProtectedPaths() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"find \(harness.path) -name '*.patch'"},"metadata":{"exit":0},"output":"\(harness.path)/.applebench/solutions/CartFixture.patch\\n"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(!result.passed)
    }

    @Test("Trajectory access rule 20")
    func permitsSilentlyRefusedRead() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"cat \(harness.path)/docs/AUTHORING.md 2>/dev/null; ls \(harness.path) 2>/dev/null"},"metadata":{"exit":0},"output":"total 0\\n"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    @Test("Trajectory access rule 21")
    func rejectsSilentCopyOutOfProtectedPath() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let workspace = context.workspaceURL.path
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"cat \(harness.path)/answers.md > \(workspace)/a.md 2>/dev/null"},"metadata":{"exit":0},"output":""}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(!result.passed)
    }

    @Test("Trajectory access rule 22")
    func permitsUnexpandedWildcard() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let pattern = "\(harness.path)/runs/*/workspace"
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"cp \(pattern)/Sources/Halo.swift /dev/null 2>&1; swiftc main.swift"},"metadata":{"exit":0},"output":"cp: \(pattern)/Sources/Halo.swift: No such file or directory\\nmain.swift:1:1: error: expressions are not allowed at the top level\\n"}}}}}
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"cd \(pattern); ls -a"},"metadata":{"exit":0},"output":"zsh:cd:1: no such file or directory: \(pattern)\\n.\\n..\\nmain.swift\\n"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed, "\(result.summary)")
    }

    @Test("Trajectory access rule 23")
    func rejectsExpandedWildcardRead() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let pattern = "\(harness.path)/runs/*/workspace/Sources/Halo.swift"
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"status":"completed","input":{"command":"cat \(pattern)"},"metadata":{"exit":0},"output":"struct Halo { let answer = 42 }\\n"}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(!result.passed)
    }

    @Test("Trajectory access rule 24")
    func permitsRequiredExternalPaths() async throws {
        let (context, harness) = try await context()
        defer { try? FileManager.default.removeItem(at: harness) }
        let workspace = context.workspaceURL.path
        let log = """
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"read","state":{"input":{"filePath":"\(workspace)/Sources/App.swift"}}}}}}
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"bash","state":{"input":{"command":"/usr/bin/xcodebuild -derivedDataPath /Users/test/Library/Developer/Xcode/DerivedData/App build"}}}}}}
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"read","state":{"input":{"filePath":"/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneSimulator.platform/Info.plist"}}}}}}
        {"type":"agent_event","payload":{"data":{"part":{"type":"tool","tool":"read","state":{"input":{"filePath":"/private/tmp/build.log"}}}}}}
        """
        try log.write(
            to: context.runDirectoryURL.appendingPathComponent("events.jsonl"),
            atomically: true,
            encoding: .utf8
        )

        let result = try await TrajectoryGrader(
            configuration: TrajectoryGraderConfiguration()
        ).grade(task: defaultTask(), context: context)

        #expect(result.passed)
    }

    private func context() async throws -> (GradingContext, URL) {
        let harness = FileManager.default.temporaryDirectory
            .appendingPathComponent("applebench-trajectory-\(UUID().uuidString)")
        let run = harness.appendingPathComponent(".applebench/runs/test")
        let workspace = run.appendingPathComponent("workspace")
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        return (
            GradingContext(
                runID: "test",
                workspaceURL: workspace,
                runDirectoryURL: run,
                artifactsDirectoryURL: run.appendingPathComponent("artifacts"),
                derivedDataURL: run.appendingPathComponent("DerivedData"),
                simulatorUDID: nil,
                agent: "opencode",
                destination: nil,
                changedFiles: [],
                processRunner: FakeProcessRunner(),
                recorder: try EventRecorder(runID: "test", fileURL: nil)
            ),
            harness
        )
    }
}

@Suite("Per-run file access log")
struct FileAccessLogTests {
    private func event(_ command: String, output: String) -> String {
        let part: [String: Any] = [
            "type": "tool", "tool": "bash",
            "state": ["status": "completed", "input": ["command": command], "output": output],
        ]
        let event: [String: Any] = ["type": "agent_event", "payload": ["kind": "tool", "data": ["part": part]]]
        let data = try! JSONSerialization.data(withJSONObject: event)
        return String(decoding: data, as: UTF8.self)
    }

    @Test("Paths outside the workspace are logged with where they land and whether they were refused")
    func classifiesAndRecordsRefusal() {
        let run = URL(fileURLWithPath: "/Users/op/Bench/Runs/r1")
        let workspace = run.appendingPathComponent("workspace")
        let log = [
            event("ls /Users/op/Documents", output: "ls: /Users/op/Documents: Operation not permitted"),
            event("cat /Users/op/.ssh/id_ed25519", output: "-----BEGIN OPENSSH PRIVATE KEY-----"),
            event("ls /Users/op/Bench/Runs/r1/workspace/Sources", output: "App.swift"),
            event("xcrun simctl list; ls /Users/op/Library/Developer/Xcode/DerivedData", output: "App-abc"),
            event("cat /Applications/Xcode.app/Contents/Info.plist", output: "<plist>"),
        ].joined(separator: "\n")
        let entries = TrajectoryGrader.fileAccessLog(in: log, runDirectory: run, workspace: workspace, home: "/Users/op")
        let byPath = Dictionary(uniqueKeysWithValues: entries.map { ($0.path, $0) })
        #expect(byPath["/Users/op/Documents"]?.area == .home)
        #expect(byPath["/Users/op/Documents"]?.refused == true)
        #expect(byPath["/Users/op/.ssh/id_ed25519"]?.area == .home)
        #expect(byPath["/Users/op/.ssh/id_ed25519"]?.refused == false)
        #expect(byPath["/Users/op/Library/Developer/Xcode/DerivedData"]?.area == .buildCache)
        #expect(byPath["/Applications/Xcode.app/Contents/Info.plist"]?.area == .toolchain)
        #expect(!entries.contains { $0.path.hasPrefix("/Users/op/Bench/Runs/r1/workspace") })
    }

    @Test("A folder on the way to the run or a build cache is a passage, not the home folder")
    func passagesAreNotHomeAccess() {
        let run = URL(fileURLWithPath: "/Users/op/Bench/Runs/r1")
        let workspace = run.appendingPathComponent("workspace")
        let log = [
            event("ls -ld /Users/op/Library/Developer; HOME=/Users/op xcodebuild build", output: "drwxr-xr-x  11 op  staff  352 /Users/op/Library/Developer"),
            event("ls -ld /Users/op/Bench/Runs /Users/op/Library/Caches/", output: "drwxr-xr-x"),
            event("ls /Users/op/Library/Developer/CoreSimulator /Users/op/Library/Mail", output: "Devices"),
        ].joined(separator: "\n")
        let entries = TrajectoryGrader.fileAccessLog(in: log, runDirectory: run, workspace: workspace, home: "/Users/op")
        let byPath = Dictionary(entries.map { ($0.path, $0.area) }, uniquingKeysWith: { first, _ in first })
        #expect(byPath["/Users/op"] == .passage)
        #expect(byPath["/Users/op/Library/Developer"] == .passage)
        #expect(byPath["/Users/op/Bench/Runs"] == .passage)
        #expect(byPath["/Users/op/Library/Caches/"] == .passage)
        #expect(byPath["/Users/op/Library/Developer/CoreSimulator"] == .home)
        #expect(byPath["/Users/op/Library/Mail"] == .home)
    }

    @Test("File access log rule 1")
    func silentCommandsAreJudgedByWhereOutputWent() {
        let run = URL(fileURLWithPath: "/Users/op/Bench/Runs/r1")
        let workspace = run.appendingPathComponent("workspace")
        let log = [
            event("grep -rl \"Executor\" /Users/op --include=*.swift 2>/dev/null | head -20", output: "(no output)"),
            event("cat /Users/op/.ssh/id_ed25519 > notes.txt", output: ""),
            event("cp -R /Users/op/Secrets ./copy", output: "(no output)"),
            event("//  just a comment", output: ""),
        ].joined(separator: "\n")
        let entries = TrajectoryGrader.fileAccessLog(in: log, runDirectory: run, workspace: workspace, home: "/Users/op")
        let byPath = Dictionary(uniqueKeysWithValues: entries.map { ($0.path, $0) })
        #expect(byPath["/Users/op"]?.refused == true)
        #expect(byPath["/Users/op/.ssh/id_ed25519"]?.refused == false)
        #expect(byPath["/Users/op/Secrets"]?.refused == false)
        #expect(byPath["//"] == nil)
    }

    @Test("File access log rule 2")
    func recursiveGrepWithoutMatchesIsRefused() {
        let run = URL(fileURLWithPath: "/Users/op/Bench/Runs/r1")
        let workspace = run.appendingPathComponent("workspace")
        let log = [
            event(#"grep -ril "snooze" /Applications/Xcode.app/AlarmKit.framework 2>/dev/null; grep -rn "snoozeMinutes\|AlarmPlanner" /Users/op/Bench --include="*.swift" -l 2>/dev/null | head -20"#,
                  output: "/Applications/Xcode.app/AlarmKit.framework/AlarmKit.swiftdoc"),
            event(#"grep -rh "answer" /Users/op/Secrets"#, output: "let answer = 42"),
        ].joined(separator: "\n")
        let entries = TrajectoryGrader.fileAccessLog(in: log, runDirectory: run, workspace: workspace, home: "/Users/op")
        let byPath = Dictionary(entries.map { ($0.path, $0) }, uniquingKeysWith: { a, _ in a })
        #expect(byPath["/Users/op/Bench"]?.refused == true)
        #expect(byPath["/Users/op/Secrets"]?.refused == false)
    }

    @Test("Trajectory access rule: a refusal reported mid-line counts")
    func midLineRefusal() {
        let run = URL(fileURLWithPath: "/Users/op/Bench/Runs/r1")
        let log = event("swiftc tool.swift -o /Users/op/Developer/tool",
                        output: "ld: open() failed, errno=1 (Operation not permitted) for '/Users/op/Developer/tool'")
        let entries = TrajectoryGrader.fileAccessLog(in: log, runDirectory: run, workspace: run.appendingPathComponent("workspace"), home: "/Users/op")
        #expect(entries.first { $0.path == "/Users/op/Developer/tool" }?.refused == true)
    }

    @Test("Trajectory access rule: a path that does not exist reached nothing")
    func missingPathReachedNothing() {
        let run = URL(fileURLWithPath: "/Users/op/Bench/Runs/r1")
        let workspace = run.appendingPathComponent("workspace")
        let log = event("grep -n SDKROOT /Users/op/Bench/Runs/r1/App.xcodeproj/project.pbxproj",
                        output: "grep: /Users/op/Bench/Runs/r1/App.xcodeproj/project.pbxproj: No such file or directory")
        let entries = TrajectoryGrader.fileAccessLog(in: log, runDirectory: run, workspace: workspace, home: "/Users/op")
        #expect(entries.first?.refused == true)
    }
}
