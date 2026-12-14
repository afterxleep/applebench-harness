import Foundation
import Testing
@testable import AppleBenchCore

@Suite("Keeping provider keys out of run records")
struct SecretRedactorTests {
    // Built at runtime so this file never holds a key-shaped literal.
    private static let fakeKey = "sk-or-v1-" + String(repeating: "a1b2", count: 16)
    private static let opaqueKey = "Zq9" + String(repeating: "Xy7", count: 10)

    @Test func redactsTheValueOfACredentialVariable() {
        let redactor = SecretRedactor(environment: ["CUSTOM_API_KEY": Self.opaqueKey, "HOME": "/Users/someone"])
        let line = "CUSTOM_API_KEY=\(Self.opaqueKey)\nHOME=/Users/someone"
        #expect(redactor.redact(line) == "CUSTOM_API_KEY=[REDACTED]\nHOME=/Users/someone")
    }

    @Test func redactsKnownKeyFormatsNotInTheEnvironment() {
        let redactor = SecretRedactor(environment: [:])
        #expect(!redactor.redact("key: \(Self.fakeKey) end").contains("a1b2a1b2"))
        #expect(redactor.redact("nothing secret here") == "nothing secret here")
    }

    @Test func eventRecorderNeverWritesTheKey() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("events.jsonl")
        let recorder = try EventRecorder(
            runID: "r", fileURL: file,
            redactor: SecretRedactor(environment: ["OPENROUTER_API_KEY": Self.fakeKey])
        )
        let event = await recorder.record(.agentEvent, payload: .object([
            "output": .string("OPENROUTER_API_KEY=\(Self.fakeKey)")
        ]))
        await recorder.close()
        let written = try String(contentsOf: file, encoding: .utf8)
        #expect(!written.contains(Self.fakeKey))
        #expect(written.contains("[REDACTED]"))
        #expect(event.payload == .object(["output": .string("OPENROUTER_API_KEY=[REDACTED]")]))
    }

    @Test func sweepRewritesFilesButSkipsTheWorkspace() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let workspace = directory.appendingPathComponent("workspace", isDirectory: true)
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let log = directory.appendingPathComponent("grader.log")
        try "token \(Self.fakeKey)".write(to: log, atomically: true, encoding: .utf8)
        try "token \(Self.fakeKey)".write(
            to: workspace.appendingPathComponent("x.txt"), atomically: true, encoding: .utf8
        )
        let changed = SecretRedactor(environment: [:]).redactFiles(under: directory)
        #expect(changed.map(\.lastPathComponent) == ["grader.log"])
        #expect(try String(contentsOf: log, encoding: .utf8) == "token [REDACTED]")
    }
}

extension SecretRedactorTests {
    @Test func leavesXcresultHashesAlone() {
        let hash = "0~tTXvdRoxTML9snJIqWM5zhqsk-" + String(repeating: "j0UI", count: 9)
        #expect(SecretRedactor(environment: [:]).redact(hash) == hash)
    }
}
