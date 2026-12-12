import Foundation

/// The device state a grader puts the run's simulator into before it judges.
///
/// The existing suite grades every app in one state: portrait, English, light,
/// default text size, hardware keyboard attached. A defect that only appears
/// outside that state is invisible to it. This is how a task says "grade this
/// rotated", or "grade this in Arabic", and it is applied after the agent has
/// exited, against the simulator provisioned for the run.
///
/// **Why FlowDeck and not `xcrun`.** Appearance, content size and contrast have
/// `simctl ui` equivalents. Orientation and language do not — there is no
/// `simctl` primitive for either. Rotation is a GSEvent plus a poll of
/// `com.apple.backboardd.plist` until the physical orientation actually
/// matches, and language is a write to the device's `.GlobalPreferences.plist`
/// followed by a reboot. Shelling to the CLI that already implements both,
/// correctly, is the difference between a task that can be graded and one that
/// cannot.
///
/// Every field is optional and an absent field is never "reset to default": a
/// state issues commands only for what it names, and `resetCommands` undoes
/// only that. A grader that reset everything would be silently changing
/// conditions the task never asked about.
public struct SimulatorDeviceState: Sendable, Codable, Equatable {
    /// `portrait`, `portrait-upside-down`, `landscape-left`, `landscape-right`.
    ///
    /// Applied where the task puts it. In `device_state` it runs before launch,
    /// which only takes on a device whose home screen rotates — iPad. On iPhone
    /// SpringBoard is portrait-only and iOS refuses the rotation, so an iPhone
    /// task turns the device under the running app with `after_state` instead.
    public var orientation: String?
    /// A language code, e.g. `ar`, `de`, `ja`. Applying it reboots the device.
    public var language: String?
    /// A locale identifier, e.g. `ar_SA`. Only meaningful alongside `language`.
    public var locale: String?
    /// `light` or `dark`.
    public var appearance: String?
    /// A content size category, e.g. `accessibility-extra-extra-extra-large`.
    public var contentSize: String?
    /// `enabled` or `disabled`.
    public var increaseContrast: String?
    /// `on` or `off`. Turning it **off** is what makes the software keyboard
    /// appear when a field gains focus, which is the only way to grade
    /// keyboard-avoidance layout.
    public var hardwareKeyboard: String?
    /// Status bar overrides, keyed by the CLI's kebab-case flag name without
    /// the leading dashes — `battery-level`, `operator-name`, `cellular-mode`.
    public var statusBar: [String: String]?
    /// Text placed on the device pasteboard before the flow runs.
    ///
    /// Carried verbatim, whitespace and all: what a link copied out of an
    /// email actually holds — a trailing newline, a leading space — is usually
    /// the thing a paste handler gets wrong.
    public var pasteboard: String?
    /// The hinge pose of an iPhone Duo: `closed`, `partially-folded`, `open`,
    /// or a whole number of degrees from 0 to 180.
    ///
    /// Neither `simctl` nor XCUITest can fold the simulator, so a layout that
    /// only exists half open is invisible to every other grader. In
    /// `device_state` the app launches into the pose; in `after_state` the
    /// device is folded under the running app. Reset puts it back to closed,
    /// the pose a Duo simulator boots in.
    public var pose: String?

    public init(
        orientation: String? = nil,
        language: String? = nil,
        locale: String? = nil,
        appearance: String? = nil,
        contentSize: String? = nil,
        increaseContrast: String? = nil,
        hardwareKeyboard: String? = nil,
        statusBar: [String: String]? = nil,
        pasteboard: String? = nil,
        pose: String? = nil
    ) {
        self.orientation = orientation
        self.language = language
        self.locale = locale
        self.appearance = appearance
        self.contentSize = contentSize
        self.increaseContrast = increaseContrast
        self.hardwareKeyboard = hardwareKeyboard
        self.statusBar = statusBar
        self.pasteboard = pasteboard
        self.pose = pose
    }

    enum CodingKeys: String, CodingKey {
        case orientation, language, locale, appearance
        case contentSize = "content_size"
        case increaseContrast = "increase_contrast"
        case hardwareKeyboard = "hardware_keyboard"
        case statusBar = "status_bar"
        case pasteboard, pose
    }

    /// The flag names `flowdeck simulator status-bar override` accepts. An
    /// unknown key is a task-authoring mistake, and passing it through would
    /// surface as an opaque CLI usage error at grading time instead.
    static let statusBarFlags: Set<String> = [
        "time", "data-network", "wifi-mode", "wifi-bars", "cellular-mode",
        "cellular-bars", "operator-name", "battery-state", "battery-level",
    ]

    static let defaultOrientation = "portrait"

    /// The named poses `flowdeck simulator pose set` accepts.
    static let poses: Set<String> = ["closed", "partially-folded", "open"]
    static let defaultPose = "closed"

    /// The arguments after `pose set` for a pose, or `nil` when it is neither
    /// a named pose nor an angle the hinge can reach.
    static func poseArguments(_ pose: String) -> [String]? {
        if poses.contains(pose) { return [pose] }
        guard let angle = Int(pose), (0...180).contains(angle) else { return nil }
        return ["angle", String(angle)]
    }

    public var isEmpty: Bool {
        applyCommands(udid: "").isEmpty
    }

    /// Whether applying this state restarts the device.
    ///
    /// There is no `simctl` primitive for the system language, so setting it
    /// means writing `.GlobalPreferences.plist` and rebooting for the change to
    /// take. Anything that installs or launches afterwards has to wait for the
    /// device to come back, or it fails against a booting simulator.
    public var reboots: Bool { language != nil }

    /// Names every setting this state changes, for the grader's summary. A run
    /// that does not say which state it graded in cannot be read later.
    public var summary: String {
        var parts: [String] = []
        if let orientation { parts.append("orientation=\(orientation)") }
        if let language { parts.append("language=\(language)") }
        if let locale { parts.append("locale=\(locale)") }
        if let appearance { parts.append("appearance=\(appearance)") }
        if let contentSize { parts.append("content-size=\(contentSize)") }
        if let increaseContrast { parts.append("increase-contrast=\(increaseContrast)") }
        if let hardwareKeyboard { parts.append("hardware-keyboard=\(hardwareKeyboard)") }
        if let statusBar, !statusBar.isEmpty {
            parts.append("status-bar=[" + statusBar.keys.sorted().joined(separator: ",") + "]")
        }
        if pasteboard != nil { parts.append("pasteboard=set") }
        if let pose { parts.append("pose=\(pose)") }
        return parts.isEmpty ? "default" : parts.joined(separator: " ")
    }

    /// What `flowdeck simulator orientation set` accepts.
    ///
    /// Deliberately not the same vocabulary the accessibility tree reports,
    /// which answers "landscape" without a side. A task author reaching for
    /// that word here got an empty runtime failure and no clue why, so the
    /// mismatch is named at load time instead.
    static let orientations: Set<String> = [
        "portrait", "portrait-upside-down", "landscape-left", "landscape-right",
    ]

    public func validate() throws {
        if let orientation, !Self.orientations.contains(orientation) {
            let hint = orientation == "landscape"
                ? " \"landscape\" is what the accessibility tree reports; setting one needs a side."
                : ""
            throw BenchmarkFailure.invalidTask(
                "device_state.orientation '\(orientation)' is not settable. Valid values: "
                    + Self.orientations.sorted().joined(separator: ", ") + "." + hint
            )
        }
        if let pose, Self.poseArguments(pose) == nil {
            throw BenchmarkFailure.invalidTask(
                "device_state.pose '\(pose)' is not settable. Valid values: "
                    + Self.poses.sorted().joined(separator: ", ") + ", or degrees from 0 to 180."
            )
        }
        if locale != nil, language == nil {
            throw BenchmarkFailure.invalidTask(
                "device_state.locale needs a language; the CLI sets the locale as part of the language write"
            )
        }
        for key in (statusBar ?? [:]).keys where !Self.statusBarFlags.contains(key) {
            throw BenchmarkFailure.invalidTask(
                "device_state.status_bar has no flag '\(key)'. Valid keys: "
                    + Self.statusBarFlags.sorted().joined(separator: ", ")
            )
        }
    }

    public func applyCommands(udid: String) -> [ProcessCommand] {
        var commands: [ProcessCommand] = []
        // The pose first: it decides which display is live, and everything
        // else is applied to the display the app will be on.
        if let pose, let arguments = Self.poseArguments(pose) {
            commands.append(flowdeck(["simulator", "pose", "set"] + arguments, udid))
        }
        if let orientation {
            commands.append(flowdeck(["simulator", "orientation", "set", orientation], udid))
        }
        if let language {
            var arguments = ["simulator", "language", "set", language]
            if let locale { arguments += ["--locale", locale] }
            commands.append(flowdeck(arguments, udid))
        }
        if let appearance {
            commands.append(flowdeck(["simulator", "appearance", "set", appearance], udid))
        }
        if let contentSize {
            commands.append(flowdeck(["simulator", "content-size", "set", contentSize], udid))
        }
        if let increaseContrast {
            commands.append(flowdeck(["simulator", "increase-contrast", "set", increaseContrast], udid))
        }
        if let hardwareKeyboard {
            commands.append(flowdeck(["simulator", "keyboard", "hardware", hardwareKeyboard], udid))
        }
        if let statusBar, !statusBar.isEmpty {
            // Sorted so the recorded command is the same on every run. An
            // unordered argv makes a grading step impossible to reproduce.
            var arguments = ["simulator", "status-bar", "override"]
            for key in statusBar.keys.sorted() {
                arguments += ["--\(key)", statusBar[key] ?? ""]
            }
            commands.append(flowdeck(arguments, udid))
        }
        if let pasteboard {
            commands.append(flowdeck(["simulator", "pasteboard", "set", pasteboard], udid))
        }
        return commands
    }

    public func resetCommands(udid: String) -> [ProcessCommand] {
        var commands: [ProcessCommand] = []
        if orientation != nil {
            commands.append(flowdeck(["simulator", "orientation", "set", Self.defaultOrientation], udid))
        }
        if language != nil {
            commands.append(flowdeck(["simulator", "language", "reset"], udid))
        }
        if appearance != nil {
            commands.append(flowdeck(["simulator", "appearance", "reset"], udid))
        }
        if contentSize != nil {
            commands.append(flowdeck(["simulator", "content-size", "reset"], udid))
        }
        if increaseContrast != nil {
            commands.append(flowdeck(["simulator", "increase-contrast", "reset"], udid))
        }
        if hardwareKeyboard != nil {
            commands.append(flowdeck(["simulator", "keyboard", "hardware", "on"], udid))
        }
        if let statusBar, !statusBar.isEmpty {
            commands.append(flowdeck(["simulator", "status-bar", "clear"], udid))
        }
        if pasteboard != nil {
            commands.append(flowdeck(["simulator", "pasteboard", "clear"], udid))
        }
        if pose != nil {
            commands.append(flowdeck(["simulator", "pose", "set", Self.defaultPose], udid))
        }
        return commands
    }

    private func flowdeck(_ arguments: [String], _ udid: String) -> ProcessCommand {
        ProcessCommand(executable: "flowdeck", arguments: arguments + ["-S", udid])
    }
}

/// Applies a ``SimulatorDeviceState`` and puts it back afterwards.
public struct SimulatorDeviceStateApplier: Sendable {
    private let grader: String
    private let context: GradingContext

    public init(grader: String, context: GradingContext) {
        self.grader = grader
        self.context = context
    }

    /// Applies `state`, runs `body`, and resets the device whatever `body` did.
    ///
    /// A state that cannot be applied is a grader *failure*, not a FAIL: the
    /// task asked to be judged rotated, and judging it upright would answer a
    /// question nobody asked. Reset failures are not fatal — the simulator is
    /// deleted at the end of the run anyway — so they are recorded and dropped
    /// rather than masking the grade.
    public func withState<T>(
        _ state: SimulatorDeviceState,
        perform body: () async throws -> T
    ) async throws -> T {
        try state.validate()
        guard !state.isEmpty else { return try await body() }
        guard let udid = context.simulatorUDID else {
            throw BenchmarkFailure.graderFailure(
                grader: grader,
                message: "device_state needs a simulator, and this run has none. "
                    + "Declare environment.simulator on the task."
            )
        }

        for command in state.applyCommands(udid: udid) {
            let result = try await context.runRecorded(command, timeout: .seconds(300))
            guard result.exitCode == 0 else {
                throw BenchmarkFailure.graderFailure(
                    grader: grader,
                    message: "Could not put the simulator into the graded state "
                        + "(\(command.displayString)): \(result.standardError.trimmed())"
                )
            }
        }
        if state.reboots {
            try await waitForBoot(udid: udid)
        }

        // Reset is awaited, not detached. A detached reset raced the next
        // grader: the language write reboots, and a reboot landing in the
        // middle of the following install is an infrastructure failure with no
        // obvious cause.
        do {
            let value = try await body()
            await reset(state, udid: udid)
            return value
        } catch {
            await reset(state, udid: udid)
            throw error
        }
    }

    private func reset(_ state: SimulatorDeviceState, udid: String) async {
        for command in state.resetCommands(udid: udid) {
            _ = try? await context.runRecorded(command, timeout: .seconds(300))
        }
        if state.reboots {
            try? await waitForBoot(udid: udid)
        }
    }

    /// Blocks until CoreSimulator reports the device fully booted.
    private func waitForBoot(udid: String) async throws {
        let result = try await context.runRecorded(
            ProcessCommand(executable: "xcrun", arguments: ["simctl", "bootstatus", udid, "-b"]),
            timeout: .seconds(600)
        )
        guard result.exitCode == 0 else {
            throw BenchmarkFailure.graderFailure(
                grader: grader,
                message: "The simulator did not come back after the state change: "
                    + result.standardError.trimmed()
            )
        }
    }
}

extension String {
    /// Trims and caps a captured stderr so a grader message stays readable.
    public func trimmed(limit: Int = 400) -> String {
        let text = trimmingCharacters(in: .whitespacesAndNewlines)
        return text.count <= limit ? text : String(text.prefix(limit)) + "…"
    }
}
