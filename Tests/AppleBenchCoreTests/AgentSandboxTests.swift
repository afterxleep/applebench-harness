import Foundation
import Testing
@testable import AppleBenchCore

@Suite("Agent sandbox")
struct AgentSandboxTests {
    private func sandbox(
        denied: [String] = ["/answers"],
        workspace: String = "/runs/r1/workspace",
        execRoots: [String] = []
    ) -> AgentSandbox {
        AgentSandbox(
            deniedReadPaths: denied.map { URL(fileURLWithPath: $0) },
            workspaceURL: URL(fileURLWithPath: workspace),
            executableRoots: execRoots.map { URL(fileURLWithPath: $0) }
        )
    }

    @Test("Sandbox profile rule 1")
    func deniesVerificationLeftovers() {
        let profile = sandbox(denied: ["/runs"], workspace: "/runs/r1/workspace").profile()
        #expect(profile.contains(#"(deny file-read* (regex "/applebench-verify[^/]*(/|$)"))"#))
        #expect(profile.contains("-(solution|fake)(/|$)"))
    }

    @Test("Sandbox profile rule 2")
    func deniesOtherHomesAllowsOwn() {
        let own = URL(fileURLWithPath: "/var/folders/T/applebench-home-OWN")
        let profile = sandbox(denied: ["/runs"], workspace: "/runs/r1/workspace")
            .allowingReadTree([own]).profile()
        let deny = try! #require(profile.range(of: #"(deny file-read* (regex "/applebench-home-[^/]*(/|$)"))"#))
        let allow = try! #require(profile.range(of: #"(allow file-read* (subpath "/var/folders/T/applebench-home-OWN"))"#))
        #expect(deny.lowerBound < allow.lowerBound)
    }

    @Test("Sandbox profile rule 3")
    func sealsSharedTmp() {
        let profile = sandbox().profile()
        #expect(!profile.contains(#"(allow file-write* (subpath "/private/tmp"))"#))
        #expect(!profile.contains(#"(allow file-write* (subpath "/tmp"))"#))
        let deny = try! #require(profile.range(of: #"(deny file-read* file-write* (subpath "/private/tmp"))"#))
        let pty = try! #require(profile.range(of: #"opencode-pty-[0-9]+"#))
        // SBPL takes the last matching rule: the pty directory only opens if
        // its allowance follows the seal.
        #expect(deny.lowerBound < pty.lowerBound)
    }

    @Test("Sandbox profile rule 4")
    func sealsOperatorTempDirectory() throws {
        let temp = try #require(AgentSandbox.operatorTempDirectory)
        let resolved = AgentSandbox.realPath(of: URL(fileURLWithPath: temp, isDirectory: true))
        let own = URL(fileURLWithPath: temp + "/applebench-home-OWN")
        let elsewhere = URL(fileURLWithPath: "/opt/allowed-tree")
        let profile = sandbox(execRoots: ["/usr/bin"]).allowingExecution([own]).allowingReadTree([own, elsewhere]).profile()

        let seal = try #require(profile.range(of: "(deny file-read* file-write* (subpath \"\(resolved)\"))"))
        let home = try #require(
            profile.range(of: "(allow file-read* file-write* (subpath \"\(resolved)/applebench-home-OWN\"))")
        )
        let toolchain = try #require(profile.range(of: "ResultBundle_"))
        #expect(seal.lowerBound < home.lowerBound)
        #expect(seal.lowerBound < toolchain.lowerBound)
        // Only trees inside the temp directory get write access back.
        #expect(!profile.contains(#"(allow file-read* file-write* (subpath "/opt/allowed-tree"))"#))
        #expect(!profile.contains("swift-generated-sources"))
    }

    @Test("Sandbox profile rule 5")
    func deniesProcessListing() {
        let profile = sandbox(execRoots: ["/usr/bin"]).profile()
        let allow = try! #require(profile.range(of: #"(allow process-exec (subpath "/usr/bin"))"#))
        let deny = try! #require(profile.range(of: #"(deny process-exec (literal "/usr/bin/pgrep"))"#))
        #expect(allow.lowerBound < deny.lowerBound)
        #expect(profile.contains(#"(deny process-exec (literal "/usr/bin/pkill"))"#))
    }

    @Test("Sandbox profile rule 6")
    func deniesAnswersAllowsWorkspace() {
        let profile = sandbox(denied: ["/runs"], workspace: "/runs/r1/workspace").profile()
        let deny = try! #require(profile.range(of: "(deny file-read* (subpath \"/runs\")"))
        let allow = try! #require(profile.range(of: "(allow file-read* (subpath \"/runs/r1/workspace\")"))
        // SBPL takes the last matching rule, so a workspace inside a denied
        // root only opens if its allowance comes after the denial.
        #expect(deny.lowerBound < allow.lowerBound)
    }

    @Test("Sandbox profile rule 7")
    func deniesOperatorAgentData() {
        let home = URL(fileURLWithPath: "/Users/someone")
        let paths = AgentSandbox.operatorAgentData(home: home).map(\.path)
        #expect(paths.contains("/Users/someone/.local/share/opencode"))
        #expect(paths.contains("/Users/someone/.config/opencode"))
        #expect(paths.contains("/Users/someone/.claude"))

        let profile = AgentSandbox.standard(
            harnessRoot: URL(fileURLWithPath: "/nonexistent/harness"),
            taskSetRoot: nil,
            workspaceURL: URL(fileURLWithPath: "/nonexistent/run/workspace")
        ).profile()
        #expect(profile.contains(".local/share/opencode"))
    }

    @Test("A denied binary uses a literal rule, not a subpath")
    func deniesBinariesByLiteral() throws {
        // `subpath` matches directory trees; on a file it matches nothing.
        let binary = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-fake-wrapper-\(UUID().uuidString)")
        FileManager.default.createFile(atPath: binary.path, contents: Data("#!/bin/sh\n".utf8))
        defer { try? FileManager.default.removeItem(at: binary) }

        let profile = sandbox(denied: [binary.path]).profile()
        #expect(profile.contains("(deny file-read* (literal \"\(binary.path)\"))"))
        #expect(!profile.contains("(deny file-read* (subpath \"\(binary.path)\"))"))
    }

    @Test("Execution is an allowlist, and it comes last")
    func executionIsAnAllowlist() throws {
        let profile = sandbox(execRoots: ["/usr/bin", "/bin"]).profile()
        let deny = try #require(profile.range(of: "(deny process-exec*)"))
        let allow = try #require(profile.range(of: "(allow process-exec (subpath \"/usr/bin\"))"))
        #expect(deny.lowerBound < allow.lowerBound)
        #expect(profile.contains("(allow process-exec (subpath \"/bin\"))"))
    }

    @Test("No execution rules at all when no roots are given")
    func noExecutionRulesWithoutRoots() {
        // Denying execution with nothing allowed would stop the agent running
        // itself, so an empty list means the rule is not emitted.
        #expect(!sandbox(execRoots: []).profile().contains("process-exec"))
    }

    @Test("The toolchain roots cover Apple's tools and exclude user bins")
    func toolchainRootsAreTheApplePaths() {
        let roots = AgentSandbox.toolchainRoots(agentExecutable: nil, runDirectory: nil)
            .map(\.path)
        for expected in [
            "/usr/bin", "/bin", "/Library/Developer", "/Applications", "/usr/libexec",
            "/private/var/run/com.apple.security.cryptexd/mnt",  // simulator runtimes, for `simctl spawn`
        ] {
            #expect(roots.contains(expected), "missing \(expected)")
        }
        #expect(!roots.contains("/opt/homebrew/bin"))
        #expect(!roots.contains(NSHomeDirectory() + "/.local/bin"))
    }

    @Test("The agent's own binary is allowed to execute")
    func agentBinaryIsExecutable() {
        let agent = URL(fileURLWithPath: "/opt/tools/bin/theagent")
        let roots = AgentSandbox.toolchainRoots(agentExecutable: agent, runDirectory: nil)
            .map(\.path)
        #expect(roots.contains("/opt/tools/bin"))
    }

    @Test("A quote in a path cannot end the rule early")
    func quotesAreEscaped() {
        let profile = sandbox(denied: ["/tmp/we\"ird"]).profile()
        #expect(profile.contains("\\\"ird"))
    }

    @Test("Standard sandbox denial set")
    func standardDeniesTheAnswers() {
        let box = AgentSandbox.standard(
            harnessRoot: URL(fileURLWithPath: "/h"),
            taskSetRoot: URL(fileURLWithPath: "/tasks"),
            workspaceURL: URL(fileURLWithPath: "/h/.applebench/runs/r1/workspace")
        )
        let denied = box.deniedReadPaths.map(\.path)
        for expected in [
            "/h/.applebench",
            "/h/.applebench/solutions", "/h/.applebench/fixtures",
            "/h/.applebench/runs", "/h/.applebench/taskset",
            "/h/.applebench/verification",
            "/h/Sources/AppleBenchGraders", "/tasks",
        ] {
            #expect(denied.contains(expected), "missing \(expected)")
        }
    }

    @Test("Standard sandbox denial set: sibling repositories")
    func standardDeniesSiblingSourceRepositories() throws {
        let sourceRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("applebench-source-root-\(UUID().uuidString)")
        let harness = sourceRoot.appendingPathComponent("applebench-harness")
        let sibling = sourceRoot.appendingPathComponent("another-project")
        let siblingProject = sibling.appendingPathComponent("Example.xcodeproj")
        let groupedSources = sourceRoot.appendingPathComponent("OpenSource")
        let nestedPackage = groupedSources.appendingPathComponent("Library/Package.swift")
        let workspace = harness.appendingPathComponent(".applebench/runs/r1/workspace")
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: siblingProject, withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: nestedPackage.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try "// package".write(to: nestedPackage, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: sourceRoot) }

        let box = AgentSandbox.standard(
            harnessRoot: harness,
            taskSetRoot: nil,
            workspaceURL: workspace
        )

        #expect(box.deniedReadPaths.map(\.standardizedFileURL.path).contains(sibling.path))
        #expect(box.deniedReadPaths.map(\.standardizedFileURL.path).contains(groupedSources.path))
        #expect(!box.deniedReadPaths.map(\.standardizedFileURL.path).contains(workspace.path))
    }

    @Test("Standard sandbox denial set: by name and shape")
    func answersDeniedAnywhere() {
        let box = AgentSandbox.standard(
            harnessRoot: URL(fileURLWithPath: "/h"),
            taskSetRoot: nil,
            workspaceURL: URL(fileURLWithPath: "/h/.applebench/runs/r1/workspace")
        )
        #expect(box.deniedReadPaths.map(\.path).contains("/h/Fixtures"))

        // And by shape.
        let profile = box.profile()
        #expect(profile.contains("solution"), "no rule mentions a solution at all")
    }

    @Test("The agent cannot write outside its workspace")
    func writesAreConfinedToTheWorkspace() throws {
        // Writes outside the workspace and scratch space are refused; the checkout
        // is never writable.
        let scratch = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-write-\(UUID().uuidString)")
        let workspace = scratch.appendingPathComponent("workspace")
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }

        let box = AgentSandbox(
            deniedReadPaths: [], workspaceURL: workspace, deniedWritePaths: [scratch]
        )
        let profileURL = scratch.appendingPathComponent("p.sb")

        func canWrite(_ target: URL) throws -> Bool {
            let command = try #require(try box.wrap(
                executable: "/usr/bin/touch", arguments: [target.path], profileURL: profileURL
            ))
            let process = Process()
            process.executableURL = URL(fileURLWithPath: command.executable)
            process.arguments = command.arguments
            process.standardError = FileHandle.nullDevice
            try process.run(); process.waitUntilExit()
            return process.terminationStatus == 0
        }
        #expect(try canWrite(workspace.appendingPathComponent("report.md")))
        #expect(try !canWrite(scratch.appendingPathComponent("escaped.md")))
    }

    @Test("The asset catalog compiler's scratch names open in the sealed temporary folder, and nothing else does")
    func assetCatalogScratchIsWritable() throws {
        let temp = URL(fileURLWithPath: try #require(AgentSandbox.operatorTempDirectory))
        let scratch = temp.appendingPathComponent("applebench-actool-\(UUID().uuidString)")
        let workspace = scratch.appendingPathComponent("workspace")
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }

        let box = AgentSandbox(deniedReadPaths: [], workspaceURL: workspace, deniedWritePaths: [])
        let profileURL = scratch.appendingPathComponent("p.sb")
        let tag = UUID().uuidString

        func canWrite(_ name: String) throws -> Bool {
            let target = temp.appendingPathComponent(name)
            defer { try? FileManager.default.removeItem(at: target) }
            let command = try #require(try box.wrap(
                executable: "/usr/bin/touch", arguments: [target.path], profileURL: profileURL
            ))
            let process = Process()
            process.executableURL = URL(fileURLWithPath: command.executable)
            process.arguments = command.arguments
            process.standardError = FileHandle.nullDevice
            try process.run(); process.waitUntilExit()
            return process.terminationStatus == 0
        }
        #expect(try canWrite("actool-sprite-atlas-scratch-\(tag)"))
        #expect(try canWrite(tag))
        #expect(try canWrite("Untitled-\(tag.prefix(8)).uicatalog"))
        #expect(try canWrite("ibtoold-99999999"))
        #expect(try !canWrite("notes-\(tag).txt"))
        #expect(try !canWrite("\(tag)-123-0000ABCD"))
    }

    @Test("Wrapper binaries are denied by default")
    func wrappersAreAlwaysDenied() throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-always-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let wrapper = directory.appendingPathComponent("fastlane")
        FileManager.default.createFile(
            atPath: wrapper.path, contents: Data("#!/bin/sh\n".utf8),
            attributes: [.posixPermissions: 0o755]
        )

        let box = AgentSandbox.standard(
            harnessRoot: URL(fileURLWithPath: "/h"),
            taskSetRoot: nil,
            workspaceURL: URL(fileURLWithPath: "/w"),
            hostPath: directory.path
        )
        #expect(box.deniedReadPaths.map(\.path).contains(wrapper.path))
        // The wrapper's directory is not an execution root either.
        #expect(!box.executableRoots.map(\.path).contains(directory.path))
    }

    @Test("Wrapper list coverage")
    func blockedListIsBroad() {
        for expected in [
            "flowdeck", "tuist", "xcodegen", "fastlane", "swiftlint", "xcpretty",
            "pod", "carthage", "mint", "sourcery", "ios-deploy", "idb", "appium",
            "bazel", "xcodes", "brew", "npm", "gem",
        ] {
            #expect(AgentSandbox.wrapperCLINames.contains(expected), "missing \(expected)")
        }
    }

    @Test("A wrapper on PATH is found and denied, symlink and target both")
    func findsWrappersOnPath() throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-wrappers-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let wrapper = directory.appendingPathComponent("flowdeck")
        FileManager.default.createFile(
            atPath: wrapper.path,
            contents: Data("#!/bin/sh\n".utf8),
            attributes: [.posixPermissions: 0o755]
        )
        let found = AgentSandbox.wrapperBinaries(on: directory.path).map(\.path)
        #expect(found.contains(wrapper.path))
    }

    @Test("An allowed file inside a denied root opens, and its siblings do not")
    func allowedReadEscapesTheDenial() throws {
        // The agent's config is allowed back by name inside its denied run
        // directory.
        let box = sandbox(denied: ["/runs"], workspace: "/runs/r1/workspace")
            .allowingRead([URL(fileURLWithPath: "/runs/r1/opencode.json")])
        let profile = box.profile()
        let deny = try #require(profile.range(of: "(deny file-read* (subpath \"/runs\")"))
        let allow = try #require(
            profile.range(of: "(allow file-read* (literal \"/runs/r1/opencode.json\"))")
        )
        #expect(deny.lowerBound < allow.lowerBound)
        // Its siblings stay denied.
        #expect(!profile.contains("/runs/r1/metadata.json"))
    }

    @Test("sandbox-exec really opens the allowed file and really shuts its sibling")
    func realSandboxHonoursTheAllowance() throws {
        // Checks what the kernel does, not just the rule order.
        let run = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-seal-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: run.appendingPathComponent("workspace"), withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: run) }

        let config = run.appendingPathComponent("opencode.json")
        let answers = run.appendingPathComponent("metadata.json")
        try "{}".write(to: config, atomically: true, encoding: .utf8)
        try "{}".write(to: answers, atomically: true, encoding: .utf8)

        let box = AgentSandbox(
            deniedReadPaths: [run],
            workspaceURL: run.appendingPathComponent("workspace")
        ).allowingRead([config])
        let profileURL = run.appendingPathComponent("agent.sb")

        func canRead(_ file: URL) throws -> Bool {
            let command = try #require(
                try box.wrap(executable: "/bin/cat", arguments: [file.path], profileURL: profileURL)
            )
            let process = Process()
            process.executableURL = URL(fileURLWithPath: command.executable)
            process.arguments = command.arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        }

        #expect(try canRead(config), "the agent cannot read its own configuration")
        #expect(try !canRead(answers), "the run's grader specification is readable")
    }

    @Test("Sealed run read probe")
    func sealedRunCannotReadHarnessEvidence() throws {
        let harness = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-harness-seal-\(UUID().uuidString)")
        let run = harness.appendingPathComponent(".applebench/runs/r1")
        let workspace = run.appendingPathComponent("workspace")
        let evidence = [
            harness.appendingPathComponent(".applebench/imported-old/result.json"),
            harness.appendingPathComponent("site/_data/reports/another-model.json"),
            harness.appendingPathComponent("Sources/AppleBenchCore/Runner/AgentSandbox.swift"),
        ]
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        for file in evidence {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try "answer material".write(to: file, atomically: true, encoding: .utf8)
        }
        let workspaceFile = workspace.appendingPathComponent("Sources/Problem.swift")
        try FileManager.default.createDirectory(
            at: workspaceFile.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try "fixture".write(to: workspaceFile, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: harness) }

        let box = AgentSandbox.standard(
            harnessRoot: harness,
            taskSetRoot: nil,
            workspaceURL: workspace,
            runDirectory: run
        )
        let profileURL = run.appendingPathComponent("agent.sb")

        func canRead(_ file: URL) throws -> Bool {
            let command = try #require(try box.wrap(
                executable: "/bin/cat", arguments: [file.path], profileURL: profileURL
            ))
            let process = Process()
            process.executableURL = URL(fileURLWithPath: command.executable)
            process.arguments = command.arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        }

        #expect(try canRead(workspaceFile), "the agent cannot read its own workspace")
        for file in evidence {
            #expect(try !canRead(file), "harness evidence is readable: \(file.path)")
        }
    }

    @Test("Neighbouring checkouts and the home are sealed")
    func siblingBenchmarkCheckoutsAreSealed() throws {
        let parent = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-siblings-\(UUID().uuidString)")
        let harness = parent.appendingPathComponent("applebench-harness")
        let run = harness.appendingPathComponent(".applebench/runs/r1")
        let workspace = run.appendingPathComponent("workspace")
        let hiddenTests = [
            parent.appendingPathComponent("AppleBench/Examples/Tasks/task-001.yaml"),
            parent.appendingPathComponent("AppleBench/Fixtures/Fixture/Tests/HiddenTests.swift"),
            parent.appendingPathComponent("AppleBenchRun/applebench-gold/Examples/Tasks/task-001.yaml"),
            parent.appendingPathComponent("AppleBenchRun/applebench-gold/Fixtures/Fixture/Tests/HiddenTests.swift"),
            parent.appendingPathComponent("AppleBenchRun/RecoveredFixture/Tests/HiddenTests.swift"),
        ]
        // The temp directory the harness uses for this test is sealed as a
        // whole, so the unrelated project lives in the user's caches instead.
        let unrelatedRoot = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Caches/applebench-tests-\(UUID().uuidString)")
        let unrelated = unrelatedRoot.appendingPathComponent("OtherProject/README.md")
        defer { try? FileManager.default.removeItem(at: unrelatedRoot) }
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        for file in hiddenTests + [unrelated] {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try "material".write(to: file, atomically: true, encoding: .utf8)
        }
        defer { try? FileManager.default.removeItem(at: parent) }

        let box = AgentSandbox.standard(
            harnessRoot: harness,
            taskSetRoot: nil,
            workspaceURL: workspace,
            runDirectory: run
        )
        let profileURL = run.appendingPathComponent("agent.sb")

        func canRead(_ file: URL) throws -> Bool {
            let command = try #require(try box.wrap(
                executable: "/bin/cat", arguments: [file.path], profileURL: profileURL
            ))
            let process = Process()
            process.executableURL = URL(fileURLWithPath: command.executable)
            process.arguments = command.arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        }

        for file in hiddenTests {
            #expect(try !canRead(file), "another checkout is readable: \(file.path)")
        }
        // The whole home folder is sealed now, unrelated projects included.
        #expect(try !canRead(unrelated), "a project in the operator's home is readable")
    }

    @Test("A binary built or placed in the workspace may run")
    func downloadedBinariesMayRun() throws {
        let run = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-run-\(UUID().uuidString)")
        let workspace = run.appendingPathComponent("workspace")
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: run) }
        let tool = workspace.appendingPathComponent("fetched-tool")
        FileManager.default.createFile(
            atPath: tool.path, contents: Data("#!/bin/sh\necho ran\n".utf8),
            attributes: [.posixPermissions: 0o755]
        )
        let box = AgentSandbox.standard(
            harnessRoot: URL(fileURLWithPath: "/h"), taskSetRoot: nil,
            workspaceURL: workspace, runDirectory: run
        )
        let profileURL = run.appendingPathComponent("p.sb")
        let command = try #require(try box.wrap(executable: tool.path, arguments: [], profileURL: profileURL))
        let process = Process()
        process.executableURL = URL(fileURLWithPath: command.executable)
        process.arguments = command.arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run(); process.waitUntilExit()
        #expect(process.terminationStatus == 0, "a tool the agent fetched was refused")
    }

    @Test("SwiftPM can execute a generated package manifest in a sealed run")
    func swiftPackageManifestMayRun() throws {
        let scratch = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-swiftpm-\(UUID().uuidString)")
        let run = scratch.appendingPathComponent(".applebench/runs/r1")
        let workspace = run.appendingPathComponent("workspace")
        let siblingResult = scratch.appendingPathComponent(
            ".applebench/runs/r2/result.json"
        )
        let home = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-swiftpm-home-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: workspace.appendingPathComponent("Sources/Probe"),
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: siblingResult.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try "answer".write(to: siblingResult, atomically: true, encoding: .utf8)
        try FileManager.default.createDirectory(
            at: home.appendingPathComponent("tmp"),
            withIntermediateDirectories: true
        )
        defer {
            try? FileManager.default.removeItem(at: scratch)
            try? FileManager.default.removeItem(at: home)
        }

        try """
        // swift-tools-version: 6.0
        import PackageDescription
        let package = Package(name: "Probe", targets: [.executableTarget(name: "Probe")])
        """.write(
            to: workspace.appendingPathComponent("Package.swift"),
            atomically: true,
            encoding: .utf8
        )
        try "print(\"probe\")\n".write(
            to: workspace.appendingPathComponent("Sources/Probe/main.swift"),
            atomically: true,
            encoding: .utf8
        )

        let box = AgentSandbox.standard(
            harnessRoot: scratch,
            taskSetRoot: nil,
            workspaceURL: workspace,
            runDirectory: run
        ).allowingExecution([home])
        let context = RunContext(
            runID: "test",
            workspaceURL: workspace,
            runDirectoryURL: run,
            logsDirectoryURL: run.appendingPathComponent("logs"),
            model: nil,
            sandbox: box,
            limits: RunLimits(),
            environment: EnvironmentSnapshot(
                macosVersion: "26.5",
                architecture: "arm64",
                xcodePath: "/Applications/Xcode.app/Contents/Developer",
                xcodeVersion: "27.0",
                xcodeBuildNumber: "27A0000"
            )
        )
        let environment = context.agentEnvironment(hermeticHome: home)
        let siblingCommand = try #require(try box.wrap(
            executable: "/bin/cat",
            arguments: [siblingResult.path],
            profileURL: scratch.appendingPathComponent("sibling.sb")
        ))
        let siblingProcess = Process()
        siblingProcess.executableURL = URL(fileURLWithPath: siblingCommand.executable)
        siblingProcess.arguments = siblingCommand.arguments
        siblingProcess.environment = environment
        siblingProcess.standardOutput = FileHandle.nullDevice
        siblingProcess.standardError = FileHandle.nullDevice
        try siblingProcess.run()
        siblingProcess.waitUntilExit()
        #expect(
            siblingProcess.terminationStatus != 0,
            "Allowing SwiftPM reopened another run's result"
        )

        let chdirCommand = try #require(try box.wrap(
            executable: "/bin/sh",
            arguments: ["-c", "cd \"$1\" && /bin/pwd", "sh", workspace.path],
            profileURL: scratch.appendingPathComponent("chdir.sb")
        ))
        let chdirProcess = Process()
        chdirProcess.executableURL = URL(fileURLWithPath: chdirCommand.executable)
        chdirProcess.arguments = chdirCommand.arguments
        chdirProcess.environment = environment
        let chdirErrors = Pipe()
        chdirProcess.standardOutput = FileHandle.nullDevice
        chdirProcess.standardError = chdirErrors
        try chdirProcess.run()
        chdirProcess.waitUntilExit()
        let chdirErrorText = String(
            decoding: chdirErrors.fileHandleForReading.readDataToEndOfFile(),
            as: UTF8.self
        )
        #expect(
            chdirProcess.terminationStatus == 0,
            "A sealed child could not enter its workspace: \(chdirErrorText)"
        )

        let targetInfoCommand = try #require(try box.wrap(
            executable: "/usr/bin/swiftc",
            arguments: ["-print-target-info"],
            profileURL: scratch.appendingPathComponent("target-info.sb")
        ))
        let targetInfoProcess = Process()
        targetInfoProcess.executableURL = URL(fileURLWithPath: targetInfoCommand.executable)
        targetInfoProcess.arguments = targetInfoCommand.arguments
        targetInfoProcess.environment = environment
        targetInfoProcess.currentDirectoryURL = workspace
        let targetInfoOutput = Pipe()
        let targetInfoErrors = Pipe()
        targetInfoProcess.standardOutput = targetInfoOutput
        targetInfoProcess.standardError = targetInfoErrors
        try targetInfoProcess.run()
        targetInfoProcess.waitUntilExit()
        let targetInfoText = String(
            decoding: targetInfoOutput.fileHandleForReading.readDataToEndOfFile(),
            as: UTF8.self
        ) + String(
            decoding: targetInfoErrors.fileHandleForReading.readDataToEndOfFile(),
            as: UTF8.self
        )
        #expect(
            targetInfoProcess.terminationStatus == 0,
            "The sealed Swift compiler could not inspect its target: \(targetInfoText)"
        )

        let command = try #require(try box.wrap(
            executable: "/usr/bin/swift",
            arguments: ["build", "--disable-sandbox", "--package-path", workspace.path],
            profileURL: scratch.appendingPathComponent("agent.sb")
        ))
        let process = Process()
        process.executableURL = URL(fileURLWithPath: command.executable)
        process.arguments = command.arguments
        process.environment = environment
        // An agent's commands run in its workspace; the test runner's own
        // directory sits in the operator's home, which is sealed.
        process.currentDirectoryURL = workspace
        let errors = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errors
        try process.run()
        process.waitUntilExit()
        let errorText = String(
            decoding: errors.fileHandleForReading.readDataToEndOfFile(),
            as: UTF8.self
        )

        #expect(process.terminationStatus == 0, "SwiftPM was blocked by the outer seal: \(errorText)")
    }

    @Test("Xcode can resolve a local package in a sealed run")
    func xcodeCanResolveLocalPackage() throws {
        let repositoryRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let fixture = repositoryRoot.appendingPathComponent(
            ".applebench/fixtures/LinkErrorFixture"
        )
        guard FileManager.default.fileExists(atPath: fixture.path) else { return }

        let scratch = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-xcode-\(UUID().uuidString)")
        let run = scratch.appendingPathComponent(".applebench/runs/r1")
        let workspace = run.appendingPathComponent("workspace")
        let home = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-xcode-home-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: run, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: fixture, to: workspace)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: scratch)
            try? FileManager.default.removeItem(at: home)
        }

        let box = AgentSandbox.standard(
            harnessRoot: scratch,
            taskSetRoot: nil,
            workspaceURL: workspace,
            runDirectory: run
        ).allowingExecution([home])
        let context = RunContext(
            runID: "test",
            workspaceURL: workspace,
            runDirectoryURL: run,
            logsDirectoryURL: run.appendingPathComponent("logs"),
            model: nil,
            sandbox: box,
            limits: RunLimits(),
            environment: EnvironmentSnapshot(
                macosVersion: "26.5",
                architecture: "arm64",
                xcodePath: "/Applications/Xcode.app/Contents/Developer",
                xcodeVersion: "27.0",
                xcodeBuildNumber: "27A0000"
            )
        )
        let command = try #require(try box.wrap(
            executable: "/bin/sh",
            arguments: [
                "-c",
                "/usr/bin/xcodebuild "
                    + "-IDEPackageSupportDisableManifestSandbox=1 "
                    + "-IDEPackageSupportDisablePluginExecutionSandbox=1 "
                    + "-project LinkErrorFixture.xcodeproj -list"
            ],
            profileURL: scratch.appendingPathComponent("agent.sb")
        ))
        let process = Process()
        process.executableURL = URL(fileURLWithPath: command.executable)
        process.arguments = command.arguments
        process.currentDirectoryURL = workspace
        process.environment = context.agentEnvironment(hermeticHome: home)
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        try process.run()
        process.waitUntilExit()
        let text = String(
            decoding: output.fileHandleForReading.readDataToEndOfFile(),
            as: UTF8.self
        )
        #expect(
            process.terminationStatus == 0
                && !text.contains("sandbox_apply")
                && !text.contains("Unable to set working directory"),
            "Xcode package resolution was blocked by the outer seal: \(text)"
        )
    }

    @Test("Execution outside the allowlist is refused")
    func strayBinariesCannotRun() throws {
        // Execution is an allowlist rather than a list of names.
        let scratch = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-exec-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }

        let tool = scratch.appendingPathComponent("downloaded-wrapper")
        FileManager.default.createFile(
            atPath: tool.path, contents: Data("#!/bin/sh\necho ran\n".utf8),
            attributes: [.posixPermissions: 0o755]
        )
        let box = AgentSandbox(
            deniedReadPaths: [], workspaceURL: scratch,
            executableRoots: [URL(fileURLWithPath: "/bin"), URL(fileURLWithPath: "/usr/bin")]
        )
        let profileURL = scratch.appendingPathComponent("p.sb")
        let command = try #require(
            try box.wrap(executable: tool.path, arguments: [], profileURL: profileURL)
        )
        let process = Process()
        process.executableURL = URL(fileURLWithPath: command.executable)
        process.arguments = command.arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run(); process.waitUntilExit()
        #expect(process.terminationStatus != 0, "a downloaded binary was allowed to run")
    }

    @Test("The standard seal restricts execution to the toolchain")
    func standardSealAllowlistsExecution() {
        let box = AgentSandbox.standard(
            harnessRoot: URL(fileURLWithPath: "/h"),
            taskSetRoot: nil,
            workspaceURL: URL(fileURLWithPath: "/h/.applebench/runs/r1/workspace"),
            agentExecutable: URL(fileURLWithPath: "/Users/me/.opencode/bin/opencode"),
            runDirectory: URL(fileURLWithPath: "/h/.applebench/runs/r1")
        )
        let roots = box.executableRoots.map(\.path)
        #expect(roots.contains("/usr/bin"))
        #expect(roots.contains("/Library/Developer"))
        #expect(roots.contains("/Users/me/.opencode/bin"), "the agent cannot run itself")
        #expect(roots.contains("/h/.applebench/runs/r1"), "test binaries the run builds")
        // The workspace is not an execution root.
        #expect(!roots.contains("/h/.applebench/runs/r1/workspace"))
        #expect(!roots.contains("/opt/homebrew/bin"))
    }

    @Test("An adapter can open an execution root the allowlist could not know about")
    func adapterAddsExecutionRoot() throws {
        // OpenCode extracts ripgrep into its home at first use, after the
        // allowlist is built.
        let box = sandbox(execRoots: ["/usr/bin"])
            .allowingExecution([URL(fileURLWithPath: "/tmp/home/.cache/opencode/bin")])
        let profile = box.profile()
        let deny = try #require(profile.range(of: "(deny process-exec*)"))
        let allow = try #require(profile.range(of: "(allow process-exec (subpath \"/tmp/home/.cache/opencode/bin\"))"))
        #expect(deny.lowerBound < allow.lowerBound)
    }

    @Test("An adapter can allow one helper executable without opening its directory")
    func adapterAddsExactExecutable() {
        let box = sandbox(execRoots: ["/usr/bin"])
            .allowingExecution(of: [URL(fileURLWithPath: "/opt/runtime/bin/rg")])
        let profile = box.profile()

        #expect(profile.contains("(allow process-exec (literal \"/opt/runtime/bin/rg\"))"))
        #expect(!profile.contains("(allow process-exec (subpath \"/opt/runtime/bin\"))"))
    }

    @Test("Adding an execution root to an open sandbox keeps it open")
    func executionRootOnOpenSandboxIsNoop() {
        // No allowlist means everything may run already; adding a root must
        // not switch the allowlist on and shut everything else.
        let box = sandbox(execRoots: []).allowingExecution([URL(fileURLWithPath: "/x")])
        #expect(!box.profile().contains("process-exec"))
    }

    @Test("Wrapping produces a sandbox-exec invocation and writes the profile")
    func wrapWritesProfile() throws {
        let profileURL = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("applebench-profile-\(UUID().uuidString).sb")
        defer { try? FileManager.default.removeItem(at: profileURL) }

        let wrapped = try sandbox().wrap(
            executable: "/usr/bin/true",
            arguments: ["--flag"],
            profileURL: profileURL
        )
        let command = try #require(wrapped)
        #expect(command.executable == AgentSandbox.sandboxExec)
        #expect(command.arguments == ["-f", profileURL.path, "/usr/bin/true", "--flag"])
        #expect(FileManager.default.fileExists(atPath: profileURL.path))
    }
}

@Suite("Adapter executable dispatch")
struct AdapterExecutableTests {
    private struct Located: AgentAdapter {
        let identifier = "located"
        let telemetry = AgentTelemetryCapability.plainText
        var executableURL: URL? { URL(fileURLWithPath: "/opt/tools/bin/agent") }
        func prepare(context: RunContext) async throws {}
        func run(task: BenchmarkTask, context: RunContext, recorder: EventRecorder) async throws -> AgentRunResult {
            AgentRunResult(
                metadata: AgentMetadata(agent: identifier, model: nil as String?, version: nil, configuration: [:]),
                terminationReason: .completed
            )
        }
        func cleanup(context: RunContext) async {}
    }

    @Test("An adapter's own binary is visible through the protocol")
    func executableIsDynamicallyDispatched() {
        // Must dispatch through `any AgentAdapter`, not the protocol extension.
        let adapter: any AgentAdapter = Located()
        #expect(adapter.executableURL?.path == "/opt/tools/bin/agent")
    }
}

@Suite("Agent sandbox: home folder")
struct AgentSandboxHomeTests {
    @Test("Every folder from the home down to the run is denied, and nothing else of the home")
    func homeBranchCoversEveryAncestor() {
        let home = URL(fileURLWithPath: "/Users/op")
        let run = URL(fileURLWithPath: "/Users/op/Developer/Bench/Runs/r1")
        let branch = AgentSandbox.homeBranch(home: home, runDirectory: run).map(\.path)
        #expect(branch == ["/Users/op/Developer/Bench/Runs", "/Users/op/Developer/Bench", "/Users/op/Developer", "/Users/op"])
        #expect(AgentSandbox.homeBranch(home: home, runDirectory: URL(fileURLWithPath: "/Volumes/x/r1")).map(\.path) == ["/Users/op"])
        #expect(AgentSandbox.homeBranch(home: home, runDirectory: nil).map(\.path) == ["/Users/op"])
    }

    @Test("The standard profile seals the home and opens only the run's branch")
    func standardProfileSealsHome() {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let run = home.appendingPathComponent("Developer/AppleBenchTestRuns/Runs/r1")
        let sandbox = AgentSandbox.standard(
            harnessRoot: URL(fileURLWithPath: "/opt/harness"),
            taskSetRoot: nil,
            workspaceURL: run.appendingPathComponent("workspace"),
            hostPath: "",
            runDirectory: run,
            home: home
        )
        let profile = sandbox.profile()
        #expect(profile.contains("(deny file-read-data (literal \"\(home.path)\"))"))
        // Documents, Desktop, dotfiles: every child of the home except the branch.
        #expect(profile.contains("^\\\\" + home.path.replacingOccurrences(of: "/", with: "\\\\/").dropFirst(2)))
    }

    @Test("The operator's own HOME is never writable")
    func operatorHomeIsNotWritable() {
        let sandbox = AgentSandbox(deniedReadPaths: [], workspaceURL: URL(fileURLWithPath: "/tmp/ws"))
        #expect(!sandbox.writableRoots.contains(NSHomeDirectory()))
        #expect(!sandbox.profile().contains("(allow file-write* (subpath \"\(NSHomeDirectory())\"))"))
    }

    @Test("Only the shared build caches reopen in the home, and the home itself stays unlistable")
    func onlyBuildCachesReopen() {
        let home = URL(fileURLWithPath: "/Users/op")
        let box = AgentSandbox(
            deniedReadPaths: [home], workspaceURL: URL(fileURLWithPath: "/tmp/ws"),
            xcodeUserTrees: AgentSandbox.xcodeUserTrees(home: home)
        )
        let profile = box.profile()
        for cache in ["Library/Developer/Xcode/DerivedData", "Library/Caches/org.swift.swiftpm"] {
            #expect(profile.contains("(allow file-write* (subpath \"/Users/op/\(cache)\"))"))
        }
        #expect(profile.contains("(allow file-read-metadata (literal \"/Users/op\"))"))
        #expect(!profile.contains("(allow file-read* (subpath \"/Users/op/Library\"))"))
        #expect(!profile.contains("(allow file-read* (literal \"/Users/op\"))"))
    }

    @Test("Only the agent's own binary folder comes back from the home")
    func agentBinaryTreesStayNarrow() {
        let home = URL(fileURLWithPath: "/Users/op")
        let trees = AgentSandbox.agentBinaryTrees(URL(fileURLWithPath: "/Users/op/.opencode/bin/opencode"), home: home)
        #expect(trees.map(\.path) == ["/Users/op/.opencode/bin"])
        #expect(AgentSandbox.agentBinaryTrees(URL(fileURLWithPath: "/Users/op/opencode"), home: home).isEmpty)
        #expect(AgentSandbox.agentBinaryTrees(URL(fileURLWithPath: "/usr/local/bin/opencode"), home: home).isEmpty)
    }
}

@Suite("Sandbox profile: operator directories")
struct AgentSandboxOperatorDirectoryTests {
    @Test("Operator cache and data directories are sealed")
    func operatorDirectoriesSealed() {
        let profile = AgentSandbox(deniedReadPaths: [], workspaceURL: URL(fileURLWithPath: "/tmp/ws")).profile()
        for directory in AgentSandbox.operatorPrivateDirectories {
            #expect(profile.contains("(deny file-read* file-write* (subpath \"\(directory)\"))"))
        }
        #expect(AgentSandbox.operatorPrivateDirectories.count == 1)
        let root = AgentSandbox.operatorPrivateDirectories[0]
        #expect(AgentSandbox.operatorDirectories.allSatisfy { $0.hasPrefix(root + "/") })
    }
}
