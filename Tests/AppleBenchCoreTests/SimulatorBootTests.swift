import Foundation
import Testing
@testable import AppleBenchCore

private final class BootLogStub: ProcessRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var logReads = 0
    private let readyAfter: Int?

    init(readyAfter: Int?) { self.readyAfter = readyAfter }

    var reads: Int { lock.withLock { logReads } }

    func run(
        _ command: ProcessCommand,
        timeout: Duration?,
        outputHandler: (@Sendable (ProcessOutputStream, String) -> Void)?
    ) async throws -> ProcessExecutionResult {
        var output = ""
        if command.arguments.contains("log") {
            let read = lock.withLock { logReads += 1; return logReads }
            if let readyAfter, read >= readyAfter {
                output = "SpringBoard notificationSourcesDidInstall: 99 sources, initialLoad=1"
            }
        }
        return ProcessExecutionResult(
            exitCode: 0, standardOutput: output, standardError: "",
            duration: .milliseconds(1), timedOut: false
        )
    }
}

struct SimulatorBootTests {
    @Test("Booting waits until SpringBoard can show a notification prompt")
    func bootWaitsForTheNotificationServer() async throws {
        let stub = BootLogStub(readyAfter: 2)
        try await SimulatorManager(processRunner: stub).bootAndWait(udid: "UDID")
        #expect(stub.reads == 2)
    }

    @Test("A notification server that never reports ready does not stop the run")
    func waitGivesUp() async {
        let stub = BootLogStub(readyAfter: nil)
        await SimulatorManager(processRunner: stub).waitForNotificationServer(udid: "UDID", limit: .milliseconds(100))
        #expect(stub.reads >= 1)
    }
}
