import Foundation

/// A macOS sandbox profile that seals an agent inside its own workspace.
///
/// Denies reads of benchmark material, confines writes to the workspace and
/// scratch space, and limits execution to an allow-list.
public struct AgentSandbox: Sendable {
    /// Directories denied to the agent.
    public let deniedReadPaths: [URL]
    /// Individual files allowed back out of those denials.
    public let allowedReadPaths: [URL]
    /// The one place the agent is expected to work, allowed back after the
    /// denials above so a workspace living under a denied root still opens.
    public let workspaceURL: URL
    /// The current run directory. Kept separate because denying a common parent
    /// also prevents Swift's driver from operating inside the allowed workspace.
    public let runDirectoryURL: URL?
    /// Roots the agent may execute from. Everything else is refused.
    public let executableRoots: [URL]
    /// Individual adapter-owned helper binaries allowed without opening the
    /// rest of the directory that contains them.
    public let executablePaths: [URL]
    /// Places the agent must never write, whatever else is allowed. Named last
    /// so no earlier allowance can re-open them.
    public let deniedWritePaths: [URL]
    /// Whole directories allowed back after the pattern denials: the agent's
    /// own hermetic home.
    public let allowedReadTrees: [URL]
    /// Outbound connections only to localhost and local sockets. The agent's
    /// model traffic then has to go through the harness's egress proxy,
    /// which tunnels to the provider's API hosts and nothing else.
    public let localNetworkOnly: Bool
    /// Loopback ports already listening on the host when the run starts.
    /// Denied even under `localNetworkOnly`.
    public let deniedLocalPorts: [Int]
    /// The per-user build caches (readable and writable, emptied before every
    /// task) plus the files and folder nodes the toolchain needs to reach them. Empty for a sandbox not built by
    /// `standard`.
    public let xcodeUserTrees: XcodeUserTrees

    public struct XcodeUserTrees: Sendable, Equatable {
        public var writableTrees: [URL]
        public var readableTrees: [URL]
        public var readableFiles: [URL]
        public var traversable: [URL]
        public init(
            writableTrees: [URL] = [], readableTrees: [URL] = [],
            readableFiles: [URL] = [], traversable: [URL] = []
        ) {
            self.writableTrees = writableTrees
            self.readableTrees = readableTrees
            self.readableFiles = readableFiles
            self.traversable = traversable
        }
    }

    public init(
        deniedReadPaths: [URL],
        workspaceURL: URL,
        executableRoots: [URL] = [],
        executablePaths: [URL] = [],
        allowedReadPaths: [URL] = [],
        deniedWritePaths: [URL] = [],
        runDirectoryURL: URL? = nil,
        allowedReadTrees: [URL] = [],
        localNetworkOnly: Bool = false,
        deniedLocalPorts: [Int] = [],
        xcodeUserTrees: XcodeUserTrees = XcodeUserTrees()
    ) {
        self.xcodeUserTrees = xcodeUserTrees
        self.deniedReadPaths = deniedReadPaths
        self.workspaceURL = workspaceURL
        self.runDirectoryURL = runDirectoryURL
        self.executableRoots = executableRoots
        self.executablePaths = executablePaths
        self.allowedReadPaths = allowedReadPaths
        self.deniedWritePaths = deniedWritePaths
        self.allowedReadTrees = allowedReadTrees
        self.localNetworkOnly = localNetworkOnly
        self.deniedLocalPorts = deniedLocalPorts
    }

    /// A copy that also lets the agent execute from `roots`, for helpers the
    /// agent's runtime unpacks into its home.
    public func allowingExecution(_ roots: [URL]) -> AgentSandbox {
        AgentSandbox(
            deniedReadPaths: deniedReadPaths,
            workspaceURL: workspaceURL,
            executableRoots: executableRoots.isEmpty ? [] : executableRoots + roots,
            executablePaths: executablePaths,
            allowedReadPaths: allowedReadPaths,
            deniedWritePaths: deniedWritePaths,
            runDirectoryURL: runDirectoryURL,
            allowedReadTrees: allowedReadTrees,
            localNetworkOnly: localNetworkOnly,
            deniedLocalPorts: deniedLocalPorts,
            xcodeUserTrees: xcodeUserTrees
        )
    }

    /// A copy that lets the agent execute only the named helper files.
    public func allowingExecution(of paths: [URL]) -> AgentSandbox {
        AgentSandbox(
            deniedReadPaths: deniedReadPaths,
            workspaceURL: workspaceURL,
            executableRoots: executableRoots,
            executablePaths: executableRoots.isEmpty && executablePaths.isEmpty
                ? []
                : executablePaths + paths,
            allowedReadPaths: allowedReadPaths,
            deniedWritePaths: deniedWritePaths,
            runDirectoryURL: runDirectoryURL,
            allowedReadTrees: allowedReadTrees,
            localNetworkOnly: localNetworkOnly,
            deniedLocalPorts: deniedLocalPorts,
            xcodeUserTrees: xcodeUserTrees
        )
    }

    /// A copy that also lets the agent read `paths`.
    ///
    /// Each adapter knows which files it puts outside the workspace; the
    /// standard denial set cannot, so it asks rather than guessing at names.
    public func allowingRead(_ paths: [URL]) -> AgentSandbox {
        AgentSandbox(
            deniedReadPaths: deniedReadPaths,
            workspaceURL: workspaceURL,
            executableRoots: executableRoots,
            executablePaths: executablePaths,
            allowedReadPaths: allowedReadPaths + paths,
            deniedWritePaths: deniedWritePaths,
            runDirectoryURL: runDirectoryURL,
            allowedReadTrees: allowedReadTrees,
            localNetworkOnly: localNetworkOnly,
            deniedLocalPorts: deniedLocalPorts,
            xcodeUserTrees: xcodeUserTrees
        )
    }

    /// A copy that also lets the agent read everything under `roots`.
    public func allowingReadTree(_ roots: [URL]) -> AgentSandbox {
        AgentSandbox(
            deniedReadPaths: deniedReadPaths,
            workspaceURL: workspaceURL,
            executableRoots: executableRoots,
            executablePaths: executablePaths,
            allowedReadPaths: allowedReadPaths,
            deniedWritePaths: deniedWritePaths,
            runDirectoryURL: runDirectoryURL,
            allowedReadTrees: allowedReadTrees + roots,
            localNetworkOnly: localNetworkOnly,
            deniedLocalPorts: deniedLocalPorts,
            xcodeUserTrees: xcodeUserTrees
        )
    }

    /// A copy whose agent may connect only to localhost and local sockets.
    public func restrictingNetworkToLocalhost(exceptPorts denied: [Int] = []) -> AgentSandbox {
        AgentSandbox(
            deniedReadPaths: deniedReadPaths,
            workspaceURL: workspaceURL,
            executableRoots: executableRoots,
            executablePaths: executablePaths,
            allowedReadPaths: allowedReadPaths,
            deniedWritePaths: deniedWritePaths,
            runDirectoryURL: runDirectoryURL,
            allowedReadTrees: allowedReadTrees,
            localNetworkOnly: true,
            deniedLocalPorts: denied,
            xcodeUserTrees: xcodeUserTrees
        )
    }

    /// TCP ports listening on the host right now, from `lsof`.
    public static func listeningPorts() -> [Int] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        process.arguments = ["-nP", "-iTCP", "-sTCP:LISTEN", "-Fn"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        var ports = Set<Int>()
        for line in String(decoding: data, as: UTF8.self).split(separator: "\n") where line.hasPrefix("n") {
            if let colon = line.lastIndex(of: ":"), let port = Int(line[line.index(after: colon)...]) {
                ports.insert(port)
            }
        }
        return ports.sorted()
    }

    /// Where a legitimate Apple-platform run needs to execute from: the Apple
    /// toolchain, the standard Unix tools it shells out to, and the agent's own
    /// binary.
    public static func toolchainRoots(
        agentExecutable: URL?,
        runDirectory: URL?
    ) -> [URL] {
        var roots = [
            "/bin", "/sbin", "/usr/bin", "/usr/sbin", "/usr/libexec",
            "/System", "/Library/Developer", "/Applications",
            // Simulator runtimes are cryptex images mounted here, not under
            // /Library/Developer. `simctl spawn` runs the program from the runtime root.
            "/private/var/run/com.apple.security.cryptexd/mnt",
        ].map { URL(fileURLWithPath: $0) }
        if let agentExecutable {
            // The agent runs from wherever it was installed, and its runtime
            // usually sits beside it.
            roots.append(agentExecutable.resolvingSymlinksInPath().deletingLastPathComponent())
        }
        if let runDirectory {
            // Build products the run itself produces, and the workspace inside it.
            roots.append(runDirectory)
        }
        return roots
    }

    /// The paths worth denying for a run, given where things live.
    ///
    /// - Parameters:
    ///   - harnessRoot: the checkout holding `.applebench` and the graders.
    ///   - taskSetRoot: the task set, when one is configured.
    ///   - workspaceURL: the agent's checkout.
    /// Third-party tools that wrap the Apple toolchain, denied as binaries.
    public static let wrapperCLINames = [
        // Harnesses and wrappers around xcodebuild
        "flowdeck", "tuist", "xcbeautify", "xcbeautify-tests", "xcpretty",
        "xcodebuild-pretty", "bcsymbolmap", "xcbuild", "buck", "buck2", "bazel",
        "bazelisk", "xctool", "swift-package-bundler",
        // Project generation and manipulation
        "xcodegen", "xcodeproj", "struct", "xcake", "xcconfig",
        // Dependency managers
        "pod", "cocoapods", "carthage", "mint", "accio", "rome", "punic",
        // Release, signing and distribution automation
        "fastlane", "match", "gym", "sigh", "pilot", "deliver", "scan", "snapshot",
        "frameit", "produce", "cert", "spaceship", "supply", "screengrab",
        "bundletool", "sentry-cli", "firebase", "appcenter", "shipit",
        // Code generation, linting and analysis
        "swiftlint", "swiftformat", "swift-format", "sourcery", "swiftgen",
        "periphery", "sourcekitten", "jazzy", "tailor", "infer", "danger",
        // Device and simulator bridges
        "ios-deploy", "idb", "idb_companion", "libimobiledevice", "ideviceinstaller",
        "idevicesyslog", "ideviceinfo", "cfgutil", "appium", "maestro", "detox",
        "waldo", "xcuitest-runner",
        // Runtime and toolchain managers, which would install any of the above
        "mise", "asdf", "rbenv", "rvm", "nodenv", "pyenv", "swiftenv",
        "xcodes", "xcversion",
        // Package managers that would fetch a replacement mid-run
        "brew", "port", "gem", "npm", "npx", "pnpm", "yarn", "bun", "pipx",
    ]

    /// Names too ordinary to match in command text. Still denied as paths.
    public static let ambiguousWrapperNames: Set<String> = [
        "struct", "match", "cert", "produce", "scan", "snapshot", "deliver",
        "pilot", "supply", "gym", "sigh", "frameit", "rome", "port", "infer",
        "danger", "firebase", "shipit", "accio", "punic", "tailor", "xcconfig",
        "bun", "time", "command", "exec", "run",
    ]

    /// The wrapper names it is safe to recognise in a command the agent typed.
    public static var distinctiveWrapperNames: Set<String> {
        Set(wrapperCLINames).subtracting(ambiguousWrapperNames)
    }

    /// Every wrapper binary reachable from a PATH, resolved to a real file.
    static func wrapperBinaries(on path: String) -> [URL] {
        let fm = FileManager.default
        var found: [URL] = []
        for directory in path.split(separator: ":").map(String.init) {
            for name in wrapperCLINames {
                let candidate = "\(directory)/\(name)"
                guard fm.isExecutableFile(atPath: candidate) else { continue }
                let resolved = URL(fileURLWithPath: candidate).resolvingSymlinksInPath()
                found.append(URL(fileURLWithPath: candidate))
                if resolved.path != candidate { found.append(resolved) }
            }
        }
        return found
    }

    /// The operator's own coding-agent logins, settings and transcripts.
    public static func operatorAgentData(home: URL = URL(fileURLWithPath: NSHomeDirectory())) -> [URL] {
        [
            ".local/share/opencode", ".config/opencode", ".local/state/opencode",
            ".claude", ".claude.json", ".codex", ".gemini", ".cursor",
            ".config/claude", ".config/codex", ".config/gemini",
        ].map { home.appendingPathComponent($0) }
    }

    /// Other copies of the benchmark kept next to this harness. A folder holding
    /// benchmark checkouts is sealed whole; an unrelated project is left alone.
    static func benchmarkCheckouts(near harnessRoot: URL) -> [URL] {
        let fm = FileManager.default
        let markers = ["Examples/Tasks", ".applebench", "Sources/AppleBenchGraders"]
        let ownPath = harnessRoot.standardizedFileURL.path

        func directories(in directory: URL) -> [URL] {
            let children = (try? fm.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.isDirectoryKey]
            )) ?? []
            return children.filter {
                (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
            }
        }
        func isCheckout(_ directory: URL) -> Bool {
            markers.contains { fm.fileExists(atPath: directory.appendingPathComponent($0).path) }
        }

        var found: [URL] = []
        for sibling in directories(in: harnessRoot.deletingLastPathComponent())
        where sibling.standardizedFileURL.path != ownPath {
            if isCheckout(sibling) || directories(in: sibling).contains(where: isCheckout) {
                found.append(sibling)
            }
        }
        return found
    }

    /// Other source repositories beside the harness. Plain directories remain
    /// available.
    static func siblingSourceRepositories(near harnessRoot: URL) -> [URL] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: harnessRoot.path) else { return [] }
        let ownPath = harnessRoot.standardizedFileURL.path
        let parent = harnessRoot.deletingLastPathComponent()

        func isSourceRepository(_ directory: URL) -> Bool {
            if fm.fileExists(atPath: directory.appendingPathComponent(".git").path)
                || fm.fileExists(atPath: directory.appendingPathComponent("Package.swift").path) {
                return true
            }
            let entries = (try? fm.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.isDirectoryKey]
            )) ?? []
            return entries.contains {
                $0.pathExtension == "xcodeproj" || $0.pathExtension == "xcworkspace"
            }
        }

        let children = (try? fm.contentsOfDirectory(
            at: parent, includingPropertiesForKeys: [.isDirectoryKey]
        )) ?? []
        return children.filter { candidate in
            guard candidate.standardizedFileURL.path != ownPath,
                  (try? candidate.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
            else { return false }
            if isSourceRepository(candidate) { return true }
            let grouped = (try? fm.contentsOfDirectory(
                at: candidate, includingPropertiesForKeys: [.isDirectoryKey]
            )) ?? []
            return grouped.contains {
                (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                    && isSourceRepository($0)
            }
        }
    }

    public static func standard(
        harnessRoot: URL,
        taskSetRoot: URL?,
        workspaceURL: URL,
        hostPath: String = ProcessInfo.processInfo.environment["PATH"] ?? "",
        agentExecutable: URL? = nil,
        runDirectory: URL? = nil,
        home: URL = URL(fileURLWithPath: NSHomeDirectory())
    ) -> AgentSandbox {
        var denied: [URL] = [
            // Denied: harness checkout. Only the path to the current run opens.
            harnessRoot,
            // Denied: harness data. Only the current run opens back up below.
            harnessRoot.appendingPathComponent(".applebench"),
            // Denied: benchmark material.
            harnessRoot.appendingPathComponent(".applebench/solutions"),
            harnessRoot.appendingPathComponent(".applebench/withheld"),
            harnessRoot.appendingPathComponent(".applebench/fixtures"),
            harnessRoot.appendingPathComponent(".applebench/runs"),
            harnessRoot.appendingPathComponent(".applebench/taskset"),
            harnessRoot.appendingPathComponent(".applebench/verification"),
            harnessRoot.appendingPathComponent("Sources/AppleBenchGraders"),
            harnessRoot.appendingPathComponent("Reports"),
            harnessRoot.appendingPathComponent("Fixtures"),
        ]
        if let taskSetRoot {
            denied.append(taskSetRoot)
        }
        // The runs root, when it lives outside `.applebench`. Only the branch
        // leading to this run opens back up.
        if let runDirectory {
            denied.append(runDirectory.deletingLastPathComponent())
        }
        // The operator's home folder. Only the branch leading to this run opens
        // back up (see `siblingDenialPatterns`); the agent's own binary is allowed
        // back below.
        denied.append(contentsOf: homeBranch(home: home, runDirectory: runDirectory))
        denied.append(contentsOf: operatorAgentData())
        denied.append(contentsOf: benchmarkCheckouts(near: harnessRoot))
        denied.append(contentsOf: siblingSourceRepositories(near: harnessRoot))
        // Third-party toolchain wrappers.
        denied.append(contentsOf: wrapperBinaries(on: hostPath))
        // Execution is an allowlist: Apple's toolchain, the agent's own binary,
        // and the products this run builds.
        return AgentSandbox(
            deniedReadPaths: denied,
            workspaceURL: workspaceURL,
            executableRoots: toolchainRoots(
                agentExecutable: agentExecutable, runDirectory: runDirectory
            ),
            deniedWritePaths: [harnessRoot] + (taskSetRoot.map { [$0] } ?? []),
            runDirectoryURL: runDirectory,
            allowedReadTrees: agentBinaryTrees(agentExecutable, home: home),
            xcodeUserTrees: xcodeUserTrees(home: home)
        )
    }

    /// The parts of the home folder the toolchain needs: Xcode's DerivedData
    /// and SwiftPM's cache, which `xcodebuild` and SwiftPM use regardless of
    /// HOME. Both are emptied before every task
    /// (`BenchmarkRunner.clearSharedBuildCaches`).
    static func xcodeUserTrees(home: URL) -> XcodeUserTrees {
        let library = home.appendingPathComponent("Library")
        let xcode = library.appendingPathComponent("Developer/Xcode")
        return XcodeUserTrees(
            writableTrees: sharedBuildCaches(home: home),
            readableTrees: [library.appendingPathComponent("org.swift.swiftpm")],
            readableFiles: [xcode.appendingPathComponent("SDKToSimulatorIndexMapping.plist")],
            traversable: [
                home,
                library,
                library.appendingPathComponent("Developer"),
                library.appendingPathComponent("Caches"),
                xcode,
            ]
        )
    }

    /// The per-user build caches an agent may use, emptied before every task.
    public static func sharedBuildCaches(home: URL = URL(fileURLWithPath: NSHomeDirectory())) -> [URL] {
        [
            home.appendingPathComponent("Library/Developer/Xcode/DerivedData"),
            home.appendingPathComponent("Library/Caches/org.swift.swiftpm"),
        ] + operatorDirectories.prefix(1).map {
            URL(fileURLWithPath: $0).appendingPathComponent("clang/ModuleCache")
        }
    }

    /// Every folder from `home` down to the parent of `runDirectory`, or the
    /// home itself when the run lives elsewhere. Denying each of them leaves
    /// open only the one child on the path to the run.
    static func homeBranch(home: URL, runDirectory: URL?) -> [URL] {
        let homePath = home.standardizedFileURL.path
        guard let runDirectory,
              runDirectory.standardizedFileURL.path.hasPrefix(homePath + "/") else {
            return [home]
        }
        var folders: [URL] = []
        var folder = runDirectory.standardizedFileURL.deletingLastPathComponent()
        while folder.path.hasPrefix(homePath) {
            folders.append(folder)
            if folder.path == homePath { break }
            folder.deleteLastPathComponent()
        }
        return folders
    }

    /// The agent's own binary, when it is installed under the home folder
    /// (OpenCode in ~/.opencode/bin, Claude Code in ~/.local/share/claude):
    /// the folder holding the executable and the one holding the file it
    /// links to. Nothing else of the home comes back.
    static func agentBinaryTrees(_ executable: URL?, home: URL) -> [URL] {
        guard let executable else { return [] }
        let homePath = home.standardizedFileURL.path + "/"
        let candidates = [executable, executable.resolvingSymlinksInPath()]
            .map { $0.deletingLastPathComponent().standardizedFileURL }
        var trees: [URL] = []
        for folder in candidates where folder.path.hasPrefix(homePath) && folder.path != home.standardizedFileURL.path {
            if !trees.contains(folder) { trees.append(folder) }
        }
        return trees
    }

    /// The sandbox profile, in Apple's SBPL.
    ///
    /// `allow default` first, because the alternative is enumerating every
    /// path a Swift toolchain touches and discovering the gaps one broken
    /// build at a time. The rules that follow subtract from it, and SBPL takes
    /// the last matching rule, so the workspace allowance has to come after
    /// the denials that contain it.
    public func profile() -> String {
        var lines = [
            "(version 1)",
            "(allow default)",
        ]
        if localNetworkOnly {
            // No request leaves the machine except through the egress proxy
            // on localhost. The simulator, Xcode and DNS speak over local
            // sockets and XPC, which stay open.
            lines.append("(deny network-outbound)")
            lines.append("(allow network-outbound (remote unix-socket))")
            lines.append(#"(allow network-outbound (remote ip "localhost:*"))"#)
            for port in deniedLocalPorts.sorted() {
                lines.append("(deny network-outbound (remote ip \"localhost:\(port)\"))")
            }
        }
        let fm = FileManager.default
        for path in deniedReadPaths {
            if let runDirectoryURL,
               let allowedChild = Self.childContaining(
                descendant: runDirectoryURL,
                beneath: path
               ) {
                // Do not blanket-deny an ancestor of the current run. Swift's
                // driver reports permissionDenied when any ancestor of its
                // working directory is denied, even when a later rule opens
                // the workspace. Deny the siblings of the branch leading to
                // this run instead.
                for spelling in spellings(of: path) {
                    lines.append("(deny file-read-data (literal \(quote(spelling))))")
                    for pattern in Self.siblingDenialPatterns(
                        root: spelling,
                        allowedChild: allowedChild
                    ) {
                        lines.append("(deny file-read* (regex \(quote(pattern))))")
                    }
                }
                continue
            }
            var isDirectory: ObjCBool = false
            let exists = fm.fileExists(atPath: path.path, isDirectory: &isDirectory)
            // `subpath` on a file matches nothing, so a binary needs `literal`.
            let rule = (exists && !isDirectory.boolValue) ? "literal" : "subpath"
            for spelling in spellings(of: path) {
                lines.append("(deny file-read* (\(rule) \(quote(spelling))))")
            }
        }
        // Denied: benchmark material, by name.
        lines.append(#"(deny file-read* (regex "/\.solution(/|$)"))"#)
        lines.append(#"(deny file-read* (regex "/solution\.patch$"))"#)
        // Denied: benchmark material.
        lines.append(#"(deny file-read* (regex "/applebench-verify[^/]*(/|$)"))"#)
        // Other runs' hermetic homes. The agent's own home is allowed back by
        // name below.
        lines.append(#"(deny file-read* (regex "/applebench-home-[^/]*(/|$)"))"#)
        lines.append(
            #"(deny file-read* (regex "/[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9][0-9][0-9][0-9][0-9]-[^/]+-(solution|fake)(/|$)"))"#
        )

        // Named files first, then the workspace. Both sit under a root that
        // was just denied wholesale, and both have to come after it.
        for path in allowedReadPaths {
            for spelling in spellings(of: path) {
                lines.append("(allow file-read* (literal \(quote(spelling))))")
            }
        }
        for root in allowedReadTrees {
            for spelling in spellings(of: root) {
                lines.append("(allow file-read* (subpath \(quote(spelling))))")
            }
        }
        // Xcode's and SwiftPM's per-user caches: the folder nodes on the way
        // can be stat'ed (not listed), and only the caches themselves open.
        for folder in xcodeUserTrees.traversable {
            for spelling in spellings(of: folder) {
                lines.append("(allow file-read-metadata (literal \(quote(spelling))))")
            }
        }
        for file in xcodeUserTrees.readableFiles {
            for spelling in spellings(of: file) {
                lines.append("(allow file-read* (literal \(quote(spelling))))")
            }
        }
        for folder in xcodeUserTrees.writableTrees + xcodeUserTrees.readableTrees {
            for spelling in spellings(of: folder) {
                lines.append("(allow file-read* (subpath \(quote(spelling))))")
            }
        }
        // A compiler or package-manifest process starts after the seal is in
        // place and must open every parent directory before it can chdir into
        // the workspace. Literal allowances open those directory nodes only.
        var ancestor = workspaceURL.deletingLastPathComponent()
        while ancestor.path != "/" && !ancestor.path.isEmpty {
            for spelling in spellings(of: ancestor) {
                lines.append("(allow file-read* (literal \(quote(spelling))))")
            }
            ancestor.deleteLastPathComponent()
        }
        // Writing is confined to the workspace.
        lines.append("(deny file-write*)")
        for spelling in spellings(of: workspaceURL) {
            lines.append("(allow file-read* (literal \(quote(spelling))))")
            lines.append("(allow file-read* (subpath \(quote(spelling))))")
            lines.append("(allow file-write* (literal \(quote(spelling))))")
            lines.append("(allow file-write* (subpath \(quote(spelling))))")
        }
        // The agent's own scratch space and its run directory still have to
        // work: temporary files, caches, and the logs the harness collects.
        for root in writableRoots {
            lines.append("(allow file-write* (subpath \(quote(root))))")
        }
        for folder in xcodeUserTrees.writableTrees {
            for spelling in spellings(of: folder) {
                lines.append("(allow file-write* (subpath \(quote(spelling))))")
            }
        }
        // Last, so nothing above re-opens them.
        for path in deniedWritePaths {
            for spelling in spellings(of: path) {
                lines.append("(deny file-write* (subpath \(quote(spelling))))")
            }
        }
        lines.append("(allow file-write* (subpath \(quote(workspaceURL.path))))")
        for spelling in spellings(of: workspaceURL) {
            lines.append("(allow file-write* (subpath \(quote(spelling))))")
        }

        // /tmp is sealed both ways; the agent has its own TMPDIR. OpenCode's pty
        // socket directory (/tmp/opencode-pty-<uid>) alone stays open.
        lines.append("(deny file-read* file-write* (subpath \"/private/tmp\"))")
        lines.append("(allow file-read* file-write* (regex #\"^/private/tmp/opencode-pty-[0-9]+(/|$)\"))")
        lines.append("(allow file-read-metadata (literal \"/private/tmp\"))")

        // The operator's per-user temporary directory is sealed both ways. The
        // agent's own home comes back, and so do the few names xcodebuild and
        // xcrun create there themselves.
        // The operator's per-user cache and data directories beside it are
        // sealed outright: nothing in them belongs to the run. The compiler's
        // module cache is pointed into the hermetic home instead
        // (CLANG_MODULE_CACHE_PATH).
        for directory in Self.operatorPrivateDirectories {
            let root = URL(fileURLWithPath: directory, isDirectory: true)
            for spelling in spellings(of: root) {
                lines.append("(deny file-read* file-write* (subpath \(quote(spelling))))")
                lines.append("(allow file-read-metadata (literal \(quote(spelling))))")
            }
            // Except the build caches inside it, emptied before every task.
            for cache in xcodeUserTrees.writableTrees where cache.path.hasPrefix(root.path + "/") {
                var folder = cache.deletingLastPathComponent()
                while folder.path.count > root.path.count {
                    for spelling in spellings(of: folder) {
                        lines.append("(allow file-read-metadata (literal \(quote(spelling))))")
                    }
                    folder.deleteLastPathComponent()
                }
                for spelling in spellings(of: cache) {
                    lines.append("(allow file-read* file-write* (subpath \(quote(spelling))))")
                }
            }
        }
        if let userTemp = Self.operatorTempDirectory {
            let tempURL = URL(fileURLWithPath: userTemp, isDirectory: true)
            let tempSpellings = spellings(of: tempURL)
            for spelling in tempSpellings {
                lines.append("(deny file-read* file-write* (subpath \(quote(spelling))))")
                lines.append("(allow file-read-metadata (literal \(quote(spelling))))")
            }
            // What this run was explicitly given that happens to sit in the
            // temp directory comes back: its hermetic home (read and write),
            // named files and trees (read), and its workspace (both).
            func insideTemp(_ url: URL) -> [String]? {
                let own = spellings(of: url)
                let inside = own.contains { path in tempSpellings.contains { path.hasPrefix($0 + "/") } }
                return inside ? own : nil
            }
            for root in allowedReadTrees {
                guard let own = insideTemp(root) else { continue }
                for spelling in own {
                    lines.append("(allow file-read* (subpath \(quote(spelling))))")
                }
            }
            // The hermetic home is the one executable root the harness puts
            // in the temp directory: the agent's tools, caches and TMPDIR.
            for root in executableRoots {
                guard let own = insideTemp(root) else { continue }
                for spelling in own {
                    lines.append("(allow file-read* file-write* (subpath \(quote(spelling))))")
                }
            }
            for path in allowedReadPaths {
                guard let own = insideTemp(path) else { continue }
                for spelling in own {
                    lines.append("(allow file-read* (literal \(quote(spelling))))")
                }
            }
            if let own = insideTemp(workspaceURL) {
                for spelling in own {
                    lines.append("(allow file-read* file-write* (literal \(quote(spelling))))")
                    lines.append("(allow file-read* file-write* (subpath \(quote(spelling))))")
                }
                // Its parent directories, as nodes only, so a child process
                // can chdir into it (see the same allowance above).
                var ancestor = workspaceURL.deletingLastPathComponent()
                while let own = insideTemp(ancestor) {
                    for spelling in own {
                        lines.append("(allow file-read* (literal \(quote(spelling))))")
                    }
                    ancestor.deleteLastPathComponent()
                }
            }
            let toolchainNames = Self.toolchainTempNames.joined(separator: "|")
            for spelling in tempSpellings {
                lines.append(
                    "(allow file-read* file-write* (regex #\"^\(Self.regexEscape(spelling))/(\(toolchainNames))\"))"
                )
            }
        }

        // Execution last, and as an allowlist.
        if !executableRoots.isEmpty || !executablePaths.isEmpty {
            lines.append("(deny process-exec*)")
            for root in executableRoots {
                // Same resolved-path handling as the read rules.
                for spelling in spellings(of: root) {
                    lines.append("(allow process-exec (subpath \(quote(spelling))))")
                }
            }
            for path in executablePaths {
                for spelling in spellings(of: path) {
                    lines.append("(allow process-exec (literal \(quote(spelling))))")
                }
            }
            // Tools that print other processes' command lines are refused.
            for tool in Self.processListingTools {
                lines.append("(deny process-exec (literal \(quote(tool))))")
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Writes the profile and returns the command that runs `command` under it.
    ///
    /// Returns `nil` when the platform has no `sandbox-exec`, so a run on a
    /// machine without it fails loudly at the caller rather than silently
    /// dropping the seal.
    public func wrap(
        executable: String,
        arguments: [String],
        profileURL: URL
    ) throws -> (executable: String, arguments: [String])? {
        guard FileManager.default.isExecutableFile(atPath: Self.sandboxExec) else { return nil }
        try profile().write(to: profileURL, atomically: true, encoding: .utf8)
        return (Self.sandboxExec, ["-f", profileURL.path, executable] + arguments)
    }

    public static let sandboxExec = "/usr/bin/sandbox-exec"

    /// Binaries that print other processes' command lines.
    static let processListingTools = ["/usr/bin/pgrep", "/usr/bin/pkill"]

    /// The operator's whole per-user folder (`/var/folders/<xx>/<id>`): its
    /// cache (`C`), data (`0`) and anything else created beside them (a
    /// shared `tmp` appeared there and collected every run's scratch files).
    /// The temp directory `T` inside it is handled on its own, and the
    /// agent's hermetic home there comes back.
    static var operatorPrivateDirectories: [String] {
        guard let cache = operatorDirectories.first else { return [] }
        return [URL(fileURLWithPath: cache).deletingLastPathComponent().path]
    }

    /// The operator's per-user cache and data directories
    /// (`/var/folders/<xx>/<id>/C` and `/0`).
    static var operatorDirectories: [String] {
        [_CS_DARWIN_USER_CACHE_DIR, _CS_DARWIN_USER_DIR].compactMap { name in
            let length = confstr(name, nil, 0)
            guard length > 0 else { return nil }
            var buffer = [CChar](repeating: 0, count: length)
            guard confstr(name, &buffer, length) > 0 else { return nil }
            let path = String(cString: buffer)
            guard path.hasPrefix("/"), path.count > 1 else { return nil }
            return path.hasSuffix("/") ? String(path.dropLast()) : path
        }
    }

    /// The operator's per-user temporary directory, which TMPDIR does not
    /// move: `/var/folders/<xx>/<id>/T`.
    static var operatorTempDirectory: String? {
        let length = confstr(_CS_DARWIN_USER_TEMP_DIR, nil, 0)
        guard length > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: length)
        guard confstr(_CS_DARWIN_USER_TEMP_DIR, &buffer, length) > 0 else { return nil }
        let path = String(cString: buffer)
        guard path.hasPrefix("/"), path.count > 1 else { return nil }
        return path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    /// Entries the toolchain itself creates in the operator's temporary
    /// directory, whatever TMPDIR says: xcrun's lookup cache, xcodebuild's
    /// result bundles and scratch directories, the build service's
    /// temporary tree, and the asset catalog compiler's scratch space.
    static let toolchainTempNames = [
        #"xcrun_db(-[^/]+)?$"#,
        #"ResultBundle_[^/]+\.xcresult(/|$)"#,
        #"TemporaryDirectory\.[^/]+(/|$)"#,
        #"swbuild\.tmp\.[^/]+(/|$)"#,
        // The asset catalog compiler: its scratch folders (one named by a
        // bare UUID), the pipes it shares with its helper, and the catalog
        // it assembles. Without these no app with an asset catalog builds.
        #"actool-[^/]+(/|$)"#,
        #"[0-9A-F]+-[0-9A-F]+-[0-9A-F]+-[0-9A-F]+-[0-9A-F]+(/|$)"#,
        #"ibtoold-[0-9]+(/|$)"#,
        #"Untitled-[^/]+\.uicatalog[^/]*(/|$)"#,
    ]

    /// Places outside the workspace an agent legitimately writes to.
    ///
    /// Its hermetic HOME and TMPDIR (both under `/var/folders`) and `/dev`
    /// for the null device. Without these the agent cannot start, and a build
    /// cannot write an intermediate.
    ///
    /// Never the harness's own `HOME` or `TMPDIR`: the profile is written by
    /// the harness process, whose HOME is the operator's real home folder.
    var writableRoots: [String] {
        ["/dev", "/private/var/folders", "/var/folders"]
    }

    /// Every spelling of a path a rule has to name. The sandbox matches paths
    /// after the kernel has resolved them, and `/tmp` and `/var` are symlinks
    /// into `/private`, so both spellings are emitted.
    private func spellings(of path: URL) -> [String] {
        let resolved = Self.realPath(of: path)
        return resolved == path.path ? [path.path] : [path.path, resolved]
    }

    /// A path with every symlink resolved, including ones Foundation leaves
    /// alone.
    ///
    /// `URL.resolvingSymlinksInPath()` returns `/var/folders/…` unchanged even
    /// though the real directory is `/private/var/folders/…`, which is exactly
    /// the case a sandbox rule must not get wrong. `realpath(3)` needs the
    /// path to exist, so the longest existing ancestor is resolved and the
    /// rest appended: a rule written before its directory is created still
    /// names the right place.
    static func realPath(of path: URL) -> String {
        var trailing: [String] = []
        var current = path.standardizedFileURL
        while current.path != "/" && !current.path.isEmpty {
            if let resolved = resolve(current.path) {
                return ([resolved.hasSuffix("/") ? String(resolved.dropLast()) : resolved]
                    + trailing.reversed()).joined(separator: "/")
            }
            trailing.append(current.lastPathComponent)
            current = current.deletingLastPathComponent()
        }
        return path.path
    }

    private static func resolve(_ path: String) -> String? {
        guard let buffer = realpath(path, nil) else { return nil }
        defer { free(buffer) }
        return String(cString: buffer)
    }

    /// Regular expressions covering every child of `root` except one.
    ///
    /// Seatbelt's regex dialect does not support negative lookahead, so the
    /// complement is expressed at the first differing character, plus the
    /// proper-prefix and longer-name cases. Run IDs are sanitized path
    /// components, but escaping here keeps the helper correct on arbitrary
    /// inputs and makes the profile safe to serialize.
    static func siblingDenialPatterns(root: String, allowedChild: String) -> [String] {
        let characters = Array(allowedChild)
        guard !characters.isEmpty else { return ["^\(regexEscape(root))/[^/]+(/|$)"] }
        let escapedRoot = regexEscape(root)
        var patterns: [String] = []

        for index in characters.indices {
            let prefix = regexEscape(String(characters[..<index]))
            let excluded = regexCharacterClassEscape(characters[index])
            patterns.append("^\(escapedRoot)/\(prefix)[^/\(excluded)][^/]*(/|$)")
        }
        for length in 1..<characters.count {
            let prefix = regexEscape(String(characters.prefix(length)))
            patterns.append("^\(escapedRoot)/\(prefix)(/|$)")
        }
        patterns.append("^\(escapedRoot)/\(regexEscape(allowedChild))[^/]+(/|$)")
        return patterns
    }

    private static func childContaining(descendant: URL, beneath ancestor: URL) -> String? {
        let ancestorPath = realPath(of: ancestor).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let descendantPath = realPath(of: descendant).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard descendantPath.hasPrefix(ancestorPath + "/") else { return nil }
        let remainder = descendantPath.dropFirst(ancestorPath.count + 1)
        return remainder.split(separator: "/", maxSplits: 1).first.map(String.init)
    }

    static func regexEscape(_ value: String) -> String {
        NSRegularExpression.escapedPattern(for: value)
    }

    private static func regexCharacterClassEscape(_ character: Character) -> String {
        switch character {
        case "\\", "]", "^", "-": return "\\\(character)"
        default: return String(character)
        }
    }

    /// SBPL string literal. A path with a quote in it would otherwise end the
    /// literal early and change what the rule denies.
    private func quote(_ path: String) -> String {
        "\"" + path.replacingOccurrences(of: "\\", with: "\\\\")
                   .replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}
