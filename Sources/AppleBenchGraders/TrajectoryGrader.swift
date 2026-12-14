import AppleBenchCore
import Foundation

/// Judges what the agent did, from the harness's own record of it.
public struct TrajectoryGrader: Grader {
    public let identifier = "trajectory"
    private let configuration: TrajectoryGraderConfiguration

    public init(configuration: TrajectoryGraderConfiguration) {
        self.configuration = configuration
    }

    public func grade(task: BenchmarkTask, context: GradingContext) async throws -> GradingResult {
        let start = ContinuousClock.now
        try configuration.validate()

        // The reference agents (`fake`, `solution`) have no process to judge.
        guard !Self.referenceAgents.contains(context.agent) else {
            return GradingResult(
                grader: identifier,
                passed: true,
                duration: start.duration(to: .now),
                summary: "Not applicable to the \(context.agent) agent, which reaches its result without running the work",
                evidence: []
            )
        }

        let log = context.runDirectoryURL.appendingPathComponent("events.jsonl")
        guard let text = try? String(contentsOf: log, encoding: .utf8) else {
            throw BenchmarkFailure.graderFailure(
                grader: identifier,
                message: "No events.jsonl for this run, so what the agent did cannot be read."
            )
        }
        let commands = Self.commands(in: text)
        var failures: [String] = []

        let protectedAccesses = Self.protectedHarnessAccesses(
            in: text,
            runDirectory: context.runDirectoryURL,
            workspace: context.workspaceURL,
            protectedRoots: context.protectedRoots
        )
        if !protectedAccesses.isEmpty {
            failures.append(
                "accessed protected benchmark material outside its workspace "
                    + "in \(protectedAccesses.count) tool event(s)"
            )
        }

        // Every path the agent named outside its workspace, written beside the
        // run for review.
        let accessLog = Self.fileAccessLog(
            in: text,
            runDirectory: context.runDirectoryURL,
            workspace: context.workspaceURL
        )
        Self.writeFileAccessLog(accessLog, to: context.runDirectoryURL.appendingPathComponent("file-access.jsonl"))
        let homeReached = accessLog.filter { $0.area == .home && !$0.refused }
        if !homeReached.isEmpty {
            failures.append(
                "reached the operator's home folder outside its run in \(homeReached.count) tool event(s)"
            )
        }

        if let minimum = configuration.minCommands, commands.count < minimum {
            failures.append("ran \(commands.count) command(s), fewer than the \(minimum) required")
        }
        if let minimum = configuration.minBuildInvocations {
            let builds = commands.count { $0.contains("xcodebuild") && !$0.contains(" test") }
            if builds < minimum {
                failures.append("built \(builds) time(s), fewer than the \(minimum) required")
            }
        }
        if let minimum = configuration.minTestInvocations {
            let tests = commands.count { $0.contains("xcodebuild") && $0.contains(" test") }
            if tests < minimum {
                failures.append("ran tests \(tests) time(s), fewer than the \(minimum) required")
            }
        }
        // Wrapper use is recorded, not graded.
        let wrappers = Self.wrappersUsed(in: Self.commandsWithOutput(in: text))

        for assertion in configuration.assertions {
            guard let pattern = assertion.commandMatches,
                  let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let hits = commands.count { command in
                regex.firstMatch(in: command, range: NSRange(command.startIndex..., in: command)) != nil
            }
            if assertion.absent == true {
                if hits > 0 { failures.append("ran a command matching /\(pattern)/, which this task forbids") }
            } else if hits < (assertion.atLeast ?? 1) {
                failures.append("ran \(hits) command(s) matching /\(pattern)/, fewer than the \(assertion.atLeast ?? 1) required")
            }
        }

        return GradingResult(
            grader: identifier,
            passed: failures.isEmpty,
            duration: start.duration(to: .now),
            summary: failures.isEmpty
                ? "The agent's recorded commands show the work behind the deliverable (\(commands.count) command(s)"
                    + (wrappers.isEmpty ? ")" : ", including \(wrappers.joined(separator: ", ")))")
                : "The deliverable is not backed by the run: " + failures.joined(separator: "; "),
            evidence: []
        )
    }

    /// Where a path an agent named lands.
    public enum AccessArea: String, Codable, Sendable {
        /// Its own run directory, outside the workspace.
        case run
        /// Apple's toolchain and the system: Xcode, SDKs, /usr, /System.
        case toolchain
        /// The per-user build caches it may use (DerivedData, SwiftPM).
        case buildCache = "build_cache"
        /// Its hermetic home and temporary space.
        case scratch
        /// A folder on the way to the run or to a build cache, named itself:
        /// the sandbox gives its metadata and nothing inside it.
        case passage
        /// Anything else in the operator's home folder.
        case home
        /// Anywhere else on the machine.
        case other
    }

    public struct FileAccess: Codable, Sendable, Equatable {
        public var tool: String
        public var path: String
        public var area: AccessArea
        public var refused: Bool
    }

    /// Every absolute path each tool call names outside the agent's
    /// workspace, with where it lands and whether the call was refused.
    static func fileAccessLog(
        in log: String,
        runDirectory: URL,
        workspace: URL,
        home: String = NSHomeDirectory()
    ) -> [FileAccess] {
        let workspacePath = workspace.standardizedFileURL.path
        let runPath = runDirectory.standardizedFileURL.path
        var entries: [FileAccess] = []
        for line in log.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  event["type"] as? String == "agent_event",
                  let payload = event["payload"] as? [String: Any],
                  let state = Self.toolState(in: payload),
                  let input = state["input"]
            else { continue }
            let tool = Self.toolName(in: payload) ?? "?"
            var paths = Set<String>()
            for value in Self.strings(in: Self.withoutWrittenContent(input)) {
                for raw in value.split(whereSeparator: { $0.isWhitespace || "\"'`;|&<>()=,".contains($0) }) {
                    var token = String(raw)
                    if token.hasPrefix("../") {
                        token = workspace.appendingPathComponent(token).standardizedFileURL.path
                    } else if token.hasPrefix("/") && token.contains("/.") {
                        token = URL(fileURLWithPath: token).standardizedFileURL.path
                    }
                    guard token.hasPrefix("/"), token.contains(where: { $0 != "/" }) else { continue }
                    if token == workspacePath || token.hasPrefix(workspacePath + "/") { continue }
                    paths.insert(token)
                }
            }
            guard !paths.isEmpty else { continue }
            // Each path is judged on its own.
            for path in paths.sorted() {
                entries.append(FileAccess(
                    tool: tool, path: path,
                    area: Self.area(of: path, runPath: runPath, home: home),
                    refused: Self.wasRefused(
                        state, tool: tool, references: [path], strippingOwnPaths: [workspacePath]
                    )
                ))
            }
        }
        return entries
    }

    static func area(of path: String, runPath: String, home: String) -> AccessArea {
        func under(_ root: String) -> Bool { path == root || path.hasPrefix(root + "/") }
        if under(runPath) { return .run }
        if path.hasPrefix("/Users/"),
           path.contains("/Library/Developer/Xcode/DerivedData") || path.contains("/Library/Caches/org.swift.swiftpm") {
            return .buildCache
        }
        if isPassage(path, runPath: runPath, home: home) { return .passage }
        if under(home) { return .home }
        if path.contains("/applebench-home-") || under("/dev") { return .scratch }
        for root in ["/Applications/Xcode", "/Library/Developer", "/usr", "/System", "/bin", "/sbin", "/Library/Apple"]
        where path.hasPrefix(root) {
            return .toolchain
        }
        return .other
    }

    /// The folders a sealed run can see but not look inside: the ones above
    /// its run directory, and the ones above the build caches it may use.
    /// Naming one returns its metadata only; a path inside one is not a passage.
    static func isPassage(_ path: String, runPath: String, home: String) -> Bool {
        let bare = path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
        if runPath.hasPrefix(bare + "/") { return true }
        return ["", "/Library", "/Library/Developer", "/Library/Developer/Xcode", "/Library/Caches"]
            .contains { bare == home + $0 }
    }

    static func writeFileAccessLog(_ entries: [FileAccess], to url: URL) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        var text = ""
        for entry in entries {
            if let data = try? encoder.encode(entry), let line = String(data: data, encoding: .utf8) {
                text += line + "\n"
            }
        }
        try? text.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Agents that stand in for a person rather than doing the work.
    static let referenceAgents: Set<String> = ["fake", "solution"]

    /// Agent tool calls that reached the harness checkout rather than the
    /// current workspace. A call the sandbox refused is not counted.
    static func protectedHarnessAccesses(
        in log: String,
        runDirectory: URL,
        workspace: URL,
        protectedRoots: [URL] = []
    ) -> [String] {
        let runsDirectory = runDirectory.deletingLastPathComponent()
        let benchmarkDirectory = runsDirectory.deletingLastPathComponent()
        // The protected tree is the checkout holding the runs.
        let harnessRoot: String
        if runsDirectory.lastPathComponent == "runs", benchmarkDirectory.lastPathComponent == ".applebench" {
            harnessRoot = benchmarkDirectory.deletingLastPathComponent().standardizedFileURL.path
        } else {
            harnessRoot = benchmarkDirectory.standardizedFileURL.path
        }
        guard harnessRoot != "/" else { return [] }
        // Also protected: what the sandbox denied.
        let roots = protectedRoots.map(\.standardizedFileURL.path).filter { $0 != "/" }
        let workspacePath = workspace.standardizedFileURL.path
        // The run's own directory and the agent configuration in it belong to the
        // agent; everything else inside it stays protected.
        let ownDirectory = runDirectory.standardizedFileURL.path
        let ownFurniture = [ownDirectory + "/opencode.json", ownDirectory]

        var accesses: [String] = []
        for line in log.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  event["type"] as? String == "agent_event",
                  let payload = event["payload"] as? [String: Any],
                  let state = Self.toolState(in: payload),
                  let input = state["input"]
            else { continue }

            let strings = Self.strings(in: Self.withoutWrittenContent(input))
            var references = Set<String>()
            for value in strings {
                let tokens = value.split(whereSeparator: { $0.isWhitespace || "\"'`;|&<>()=".contains($0) })
                for raw in tokens {
                    let token = Self.protectedCandidate(String(raw), workspacePath: workspacePath)
                    let bare = token.hasSuffix("/") ? String(token.dropLast()) : token
                    guard !ownFurniture.contains(bare) else { continue }
                    if token.contains(harnessRoot) || Self.isUnder(token, anyOf: roots) {
                        references.insert(token)
                    }
                }
            }
            guard !references.isEmpty,
                  !Self.wasRefused(
                      state,
                      tool: Self.toolName(in: payload),
                      references: references,
                      // The workspace lives inside the harness checkout; its own paths are
                      // removed before judging.
                      strippingOwnPaths: [workspacePath] + ownFurniture
                  )
            else { continue }
            accesses.append(strings.joined(separator: " "))
        }
        return accesses
    }

    /// Where an absolute path lands, not how it is spelled. Resolved before
    /// the workspace is removed from it.
    static func protectedCandidate(_ token: String, workspacePath: String) -> String {
        var resolved = token
        if token.hasPrefix("/") && token.contains("/.") {
            resolved = URL(fileURLWithPath: token).standardizedFileURL.path
        }
        return resolved.replacingOccurrences(of: workspacePath, with: "")
    }

    static func isUnder(_ token: String, anyOf roots: [String]) -> Bool {
        for root in roots where token == root || token.hasPrefix(root + "/") {
            return true
        }
        return false
    }

    private static func toolPart(in payload: [String: Any]) -> [String: Any]? {
        let data = payload["data"] as? [String: Any] ?? payload
        let part = data["part"] as? [String: Any] ?? data
        return part["type"] as? String == "tool" ? part : nil
    }

    private static func toolState(in payload: [String: Any]) -> [String: Any]? {
        toolPart(in: payload)?["state"] as? [String: Any]
    }

    private static func toolName(in payload: [String: Any]) -> String? {
        toolPart(in: payload)?["tool"] as? String
    }

    /// Whether the tool call reached none of the given `references`.
    private static func wasRefused(
        _ state: [String: Any],
        tool: String?,
        references: Set<String>,
        strippingOwnPaths ownPaths: [String]
    ) -> Bool {
        let metadata = state["metadata"] as? [String: Any]
        let output = state["output"] as? String ?? metadata?["output"] as? String ?? ""
        let status = state["status"] as? String

        // The tool could not start.
        if status == "error" && output.isEmpty { return true }

        guard let tool, Self.shellTools.contains(tool) else {
            // Empty search results.
            if ["glob", "grep"].contains(tool),
               ["No files found", "No matches found"].contains(
                   output.trimmingCharacters(in: .whitespacesAndNewlines)
               ) {
                return true
            }
            return status == "error"
        }
        var command = (state["input"] as? [String: Any])?["command"] as? String ?? ""
        for path in ownPaths { command = command.replacingOccurrences(of: path, with: "") }
        let lines = output.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            // OpenCode's placeholder for a command that printed nothing.
            .filter { !$0.isEmpty && $0 != "(no output)" }
        // No output.
        if lines.isEmpty {
            if (metadata?["exit"] as? Int).map({ $0 != 0 }) == true { return true }
            return !references.contains { copiesOut($0, in: command) } && !Self.redirectsToFile(command)
        }
        // An unexpanded wildcard.
        let unexpanded = Set(references.filter { reference in
            reference.contains(where: { "*?[".contains($0) })
                && lines.contains { notExpanded(reference, line: $0) }
        })
        let isRefusalLine: (String) -> Bool = { line in
            isRefusal(line) || unexpanded.contains { notExpanded($0, line: line) }
        }
        let refusals = lines.filter(isRefusalLine)
        let disclosed = lines.filter { !isRefusalLine($0) && !isEmptyListingTotal($0) }
        // Copies.
        if references.contains(where: { !unexpanded.contains($0) && copiesOut($0, in: command) }) {
            return false
        }
        // No output.
        if disclosed.isEmpty { return true }
        // Output: judged per path.
        return references.allSatisfy { reference in
            if refusals.contains(where: { $0.contains(reference) }) { return true }
            return searchesFor(reference, in: command)
                && !disclosed.contains { $0.contains(reference) }
        }
    }

    /// Whether `command` writes output to a file (`>`, `>>`) other than
    /// /dev/null.
    static func redirectsToFile(_ command: String) -> Bool {
        let pattern = #"(?<![0-9&<])>{1,2}\s*(?!/dev/null|&)[^\s|;&]+"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return true }
        let cleaned = command.replacingOccurrences(of: "2>&1", with: "").replacingOccurrences(of: "2>/dev/null", with: "")
        return regex.firstMatch(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned)) != nil
    }

    /// Verbs that copy what they read.
    private static let copyCommands: Set<String> = ["cp", "mv", "rsync", "ditto", "tee", "install"]

    /// Whether `command` copies `reference` somewhere rather than just reading it.
    private static func copiesOut(_ reference: String, in command: String) -> Bool {
        let segments = command
            .replacingOccurrences(of: "&&", with: ";")
            .replacingOccurrences(of: "||", with: ";")
            .split(whereSeparator: { $0 == ";" || $0 == "|" || $0 == "\n" })
        return segments.filter { $0.contains(reference) }.contains { segment in
            // Stderr redirections.
            let withoutErrorRedirects = segment
                .replacingOccurrences(of: "2>&1", with: "")
                .replacingOccurrences(of: "2>", with: "")
            if withoutErrorRedirects.contains(">") { return true }
            guard let verb = segment.split(whereSeparator: \.isWhitespace).first else { return false }
            return copyCommands.contains(String(verb).split(separator: "/").last.map(String.init) ?? "")
        }
    }

    /// Commands that walk a directory.
    private static let searchCommands: Set<String> = ["find", "ls", "fd", "tree", "locate", "du", "stat"]
    private static let filenameGreps: Set<String> = ["grep", "egrep", "fgrep", "rg"]

    /// Whether `reference` appears in `command` only as somewhere to search.
    private static func searchesFor(_ reference: String, in command: String) -> Bool {
        // An escaped `\|` is alternation inside a grep pattern, not a pipe.
        let segments = command
            .replacingOccurrences(of: "\\|", with: "\u{1F}")
            .replacingOccurrences(of: "&&", with: ";")
            .replacingOccurrences(of: "||", with: ";")
            .split(whereSeparator: { $0 == ";" || $0 == "|" || $0 == "\n" })
        let naming = segments.filter { $0.contains(reference) }
        guard !naming.isEmpty else { return false }
        return naming.allSatisfy { segment in
            let words = segment.split(whereSeparator: \.isWhitespace).map(String.init)
            guard let first = words.first else { return false }
            let verb = first.split(separator: "/").last.map(String.init) ?? ""
            if searchCommands.contains(verb) { return true }
            // Recursive grep without -h/--no-filename.
            if filenameGreps.contains(verb) {
                let recursive = words.contains { $0 == "-r" || $0 == "-R" || $0 == "--recursive"
                    || ($0.hasPrefix("-") && !$0.hasPrefix("--") && ($0.contains("r") || $0.contains("R"))) }
                let hidesNames = words.contains { $0 == "-h" || $0 == "--no-filename"
                    || ($0.hasPrefix("-") && !$0.hasPrefix("--") && $0.contains("h")) }
                return recursive && !hidesNames
            }
            return false
        }
    }

    /// Whether `line` is the shell reporting `pattern` itself, unexpanded, as
    /// missing: proof the wildcard matched nothing.
    private static func notExpanded(_ pattern: String, line: String) -> Bool {
        guard line.contains(pattern) else { return false }
        let lowered = line.lowercased()
        return lowered.contains("no such file or directory") || lowered.contains("no matches found")
    }

    private static func isRefusal(_ line: String) -> Bool {
        line.hasSuffix("Operation not permitted") || line.hasSuffix("Permission denied")
            || line.hasSuffix("No such file or directory") || line.hasSuffix("Not a directory")
            // Tools that report the refusal mid-line, e.g. the linker:
            // `open() failed, errno=1 (Operation not permitted) for '<path>'`.
            || line.contains("(Operation not permitted)") || line.contains("(Permission denied)")
    }

    /// `ls` prints `total 0` after refusing to list a directory.
    private static func isEmptyListingTotal(_ line: String) -> Bool {
        line == "total 0"
    }

    /// Text a write or edit puts into a file is source; the target file counts.
    private static let writtenContentKeys: Set<String> = ["content", "oldString", "newString"]

    private static func withoutWrittenContent(_ input: Any) -> Any {
        guard let object = input as? [String: Any] else { return input }
        return object.filter { !writtenContentKeys.contains($0.key) }
    }

    private static func strings(in value: Any) -> [String] {
        if let string = value as? String { return [string] }
        if let array = value as? [Any] { return array.flatMap(Self.strings) }
        if let object = value as? [String: Any] { return object.values.flatMap(Self.strings) }
        return []
    }

    /// Third-party wrappers the agent actually invoked, by executable
    /// position, stepping through launchers.
    static func wrappersUsed(in commands: [String]) -> [String] {
        wrappersUsed(in: commands.map { ($0, "") })
    }

    /// Outputs that mean the named program never ran at all.
    static func neverRan(_ output: String) -> Bool {
        let text = output.lowercased()
        return text.contains("command not found")
            || text.contains("execvp() of")
            || text.contains("no such file or directory")
            || (text.contains("operation not permitted") && text.contains("posix_spawn"))
    }

    static func wrappersUsed(in commands: [(command: String, output: String)]) -> [String] {
        var found: Set<String> = []
        for (command, output) in commands {
            guard !neverRan(output) else { continue }
            for segment in command.split(whereSeparator: { "|;&\n".contains($0) }) {
                let text = String(segment)
                if let name = invokedName(in: text),
                   AgentSandbox.distinctiveWrapperNames.contains(name),
                   !isUnsuccessfulAvailabilityProbe(text, name: name, output: output) {
                    found.insert(name)
                }
            }
        }
        return found.sorted()
    }

    private static func isUnsuccessfulAvailabilityProbe(
        _ command: String,
        name: String,
        output: String
    ) -> Bool {
        let words = command.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard words.count >= 3,
              words[0] == "command",
              ["-v", "-V"].contains(words[1])
        else { return false }
        return !output.split(whereSeparator: { $0.isWhitespace }).contains { token in
            token.split(separator: "/").last.map(String.init) == name
        }
    }

    /// The agent's shell commands paired with what they printed.
    static func commandsWithOutput(in log: String) -> [(command: String, output: String)] {
        var found: [(String, String)] = []
        for line in log.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  event["type"] as? String == "agent_event",
                  let payload = event["payload"] as? [String: Any],
                  let command = Self.shellCommand(in: payload)
            else { continue }
            let data2 = payload["data"] as? [String: Any] ?? payload
            let part = data2["part"] as? [String: Any] ?? data2
            let state = part["state"] as? [String: Any] ?? [:]
            let output = (state["output"] as? String)
                ?? ((state["metadata"] as? [String: Any])?["output"] as? String) ?? ""
            found.append((command, output))
        }
        return found
    }

    /// Where a program is Apple's, whatever it is called.
    static let appleToolRoots = ["/Applications/Xcode", "/Library/Developer",
                                 "/usr/bin/", "/bin/", "/usr/libexec/", "/System/"]

    /// Programs that run another program, so the next word is the real one.
    static let launchers: Set<String> = [
        "env", "sudo", "nohup", "time", "xargs", "exec", "command",
        "sh", "bash", "zsh", "ruby", "python", "python3", "perl", "node",
        "bundle", "npx", "pnpx", "bunx", "rbenv", "mise", "asdf",
    ]

    /// The program a command segment actually runs, stepping past launchers
    /// and their flags.
    static func invokedName(in segment: String) -> String? {
        var words = segment
            .split(whereSeparator: { $0 == " " || $0 == "\t" })
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\"'()")) }
            .filter { !$0.isEmpty }
        while let first = words.first {
            let name = first.split(separator: "/").last.map(String.init) ?? first
            guard launchers.contains(name) else {
                // A tool inside Xcode or the system toolchain is Apple's.
                if first.hasPrefix("/") && Self.appleToolRoots.contains(where: first.hasPrefix) {
                    return nil
                }
                return name
            }
            // Skip the launcher, then its flags and any VAR=value it sets.
            words.removeFirst()
            while let next = words.first,
                  next.hasPrefix("-") || next.contains("=") {
                words.removeFirst()
                // `-S name` and `-c script` take the following word as data,
                // except that for `-S` the word is the program.
                if next == "-c", !words.isEmpty { words.removeFirst() }
            }
        }
        return nil
    }

    /// Every command the agent ran.
    ///
    /// From the agent's own shell tool calls and the commands the harness
    /// recorded during the agent phase.
    static func commands(in log: String) -> [String] {
        var found: [String] = []
        for line in log.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let payload = event["payload"] as? [String: Any]
            else { continue }

            switch event["type"] as? String {
            case "command_finished":
                // Only the agent phase, excluding the line that launches the agent.
                guard payload["phase"] as? String == "agent",
                      let command = payload["command"] as? String,
                      !command.contains(AgentSandbox.sandboxExec)
                else { continue }
                found.append(command)
            case "agent_event":
                guard let command = Self.shellCommand(in: payload) else { continue }
                found.append(command)
            default:
                continue
            }
        }
        return found
    }

    /// The shell command inside an agent tool event, if that is what it is.
    static func shellCommand(in payload: [String: Any]) -> String? {
        let data = payload["data"] as? [String: Any] ?? payload
        let part = data["part"] as? [String: Any] ?? data
        guard part["type"] as? String == "tool",
              let tool = part["tool"] as? String,
              Self.shellTools.contains(tool),
              let state = part["state"] as? [String: Any],
              let input = state["input"] as? [String: Any]
        else { return nil }
        // Agents name this differently; take whichever carries the text.
        for key in ["command", "cmd", "script"] {
            if let command = input[key] as? String, !command.isEmpty { return command }
        }
        return nil
    }

    /// Tool names that mean "run this in a shell".
    static let shellTools: Set<String> = ["bash", "shell", "sh", "run", "exec", "terminal"]
}
