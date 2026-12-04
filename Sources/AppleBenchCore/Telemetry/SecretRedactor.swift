import Foundation

/// Removes provider credentials from anything a run writes to disk.
///
/// The agent's provider key reaches it as an environment variable, so any
/// command the agent runs (`env`, `printenv`, a crash dump) can print it, and
/// that output lands in `events.jsonl` and `logs/`. Run directories are
/// committed, so every byte a run writes passes through here first.
///
/// Two layers: the exact values of credential-shaped variables in the
/// harness's own environment (whatever key this run was given), and the known
/// provider key formats.
public struct SecretRedactor: Sendable {
    public static let placeholder = "[REDACTED]"

    /// The redactor for this process, built once from its environment.
    public static let shared = SecretRedactor(environment: ProcessInfo.processInfo.environment)

    private let values: [String]
    private static let patterns: [NSRegularExpression] = [
        #"sk-or-v1-[A-Za-z0-9]{20,}"#,           // OpenRouter
        #"sk-ant-[A-Za-z0-9_\-]{20,}"#,          // Anthropic
        #"sk-proj-[A-Za-z0-9_\-]{20,}"#,         // OpenAI project keys
        #"sk-[A-Za-z0-9]{32,}"#,                 // OpenAI and compatible
        #"xai-[A-Za-z0-9]{20,}"#,                // xAI
        #"AIza[0-9A-Za-z_\-]{30,}"#,             // Google
        #"gh[pousr]_[A-Za-z0-9]{30,}"#,          // GitHub tokens
        #"eyJ[A-Za-z0-9_\-]{20,}\.[A-Za-z0-9_\-]{20,}\.[A-Za-z0-9_\-]{10,}"#, // JWT / OAuth access tokens
    ].map { try! NSRegularExpression(pattern: #"(?<![A-Za-z0-9_~\-])"# + $0) }

    /// - Parameter environment: Variables whose name says they hold a
    ///   credential contribute their value, when it is long enough not to
    ///   match ordinary text.
    public init(environment: [String: String], extraValues: [String] = []) {
        let credentialName = try! NSRegularExpression(
            pattern: #"(API_KEY|APIKEY|_TOKEN|_SECRET|PASSWORD|_KEY)$"#,
            options: [.caseInsensitive]
        )
        var values = extraValues
        for (name, value) in environment {
            let range = NSRange(name.startIndex..., in: name)
            guard credentialName.firstMatch(in: name, range: range) != nil else { continue }
            values.append(value)
        }
        self.values = Array(Set(values.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }))
            .filter { $0.count >= 16 && !$0.contains("/") && !$0.contains(" ") }
            .sorted { $0.count > $1.count }
    }

    public func redact(_ text: String) -> String {
        var result = text
        for value in values where result.contains(value) {
            result = result.replacingOccurrences(of: value, with: Self.placeholder)
        }
        for pattern in Self.patterns {
            let range = NSRange(result.startIndex..., in: result)
            result = pattern.stringByReplacingMatches(
                in: result, range: range, withTemplate: Self.placeholder
            )
        }
        return result
    }

    public func containsSecret(_ text: String) -> Bool {
        redact(text) != text
    }

    /// Rewrites every text file under `directory` with secrets removed,
    /// skipping the paths a run never commits (the workspace, build output).
    /// The last line of defence for writers that bypass ``redact(_:)``.
    @discardableResult
    public func redactFiles(
        under directory: URL,
        skipping skipped: Set<String> = ["workspace", "DerivedData", "build", "home", "tmp"]
    ) -> [URL] {
        var changed: [URL] = []
        let keys: [URLResourceKey] = [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey]
        guard let enumerator = FileManager.default.enumerator(
            at: directory, includingPropertiesForKeys: keys
        ) else { return changed }
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: Set(keys))
            if values?.isSymbolicLink == true { continue }
            if values?.isDirectory == true {
                if skipped.contains(url.lastPathComponent) { enumerator.skipDescendants() }
                continue
            }
            guard values?.isRegularFile == true,
                  (values?.fileSize ?? 0) <= 256 * 1024 * 1024,
                  let data = try? Data(contentsOf: url),
                  let text = String(data: data, encoding: .utf8) else { continue }
            let clean = redact(text)
            if clean != text, (try? clean.write(to: url, atomically: true, encoding: .utf8)) != nil {
                changed.append(url)
            }
        }
        return changed
    }
}
