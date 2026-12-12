import Foundation

/// A grader entry in a task definition.
///
/// Modeled as an enum with strongly typed associated configuration so the
/// schema stays fully typed without collapsing into `[String: Any]`. The YAML
/// discriminator is the `type` key.
public enum GraderSpecification: Sendable, Equatable {
    case build(BuildGraderConfiguration)
    case xctest(XCTestGraderConfiguration)
    case xcuitest(XCUITestGraderConfiguration)
    case file(FileGraderConfiguration)
    case runtime(RuntimeGraderConfiguration)
    case xcodeproj(XcodeprojGraderConfiguration)
    case uiflow(UIFlowGraderConfiguration)
    case mutation(MutationGraderConfiguration)
    case trajectory(TrajectoryGraderConfiguration)
    case design(DesignGraderConfiguration)

    /// The `type` discriminator value for this grader.
    public var type: GraderType {
        switch self {
        case .build: .build
        case .xctest: .xctest
        case .xcuitest: .xcuitest
        case .file: .file
        case .runtime: .runtime
        case .xcodeproj: .xcodeproj
        case .uiflow: .uiflow
        case .mutation: .mutation
        case .trajectory: .trajectory
        case .design: .design
        }
    }
}

public enum GraderType: String, Sendable, Codable, CaseIterable {
    case build
    case xctest
    case xcuitest
    case file
    case runtime
    case xcodeproj
    case uiflow
    case mutation
    case trajectory
    case design
}

extension GraderSpecification: Codable {
    private enum CodingKeys: String, CodingKey {
        case type
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(GraderType.self, forKey: .type)
        switch type {
        case .build:
            self = .build(try BuildGraderConfiguration(from: decoder))
        case .xctest:
            self = .xctest(try XCTestGraderConfiguration(from: decoder))
        case .xcuitest:
            self = .xcuitest(try XCUITestGraderConfiguration(from: decoder))
        case .file:
            self = .file(try FileGraderConfiguration(from: decoder))
        case .runtime:
            self = .runtime(try RuntimeGraderConfiguration(from: decoder))
        case .xcodeproj:
            self = .xcodeproj(try XcodeprojGraderConfiguration(from: decoder))
        case .uiflow:
            self = .uiflow(try UIFlowGraderConfiguration(from: decoder))
        case .mutation:
            self = .mutation(try MutationGraderConfiguration(from: decoder))
        case .trajectory:
            self = .trajectory(try TrajectoryGraderConfiguration(from: decoder))
        case .design:
            self = .design(try DesignGraderConfiguration(from: decoder))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type, forKey: .type)
        switch self {
        case .build(let configuration):
            try configuration.encode(to: encoder)
        case .xctest(let configuration):
            try configuration.encode(to: encoder)
        case .xcuitest(let configuration):
            try configuration.encode(to: encoder)
        case .file(let configuration):
            try configuration.encode(to: encoder)
        case .runtime(let configuration):
            try configuration.encode(to: encoder)
        case .xcodeproj(let configuration):
            try configuration.encode(to: encoder)
        case .uiflow(let configuration):
            try configuration.encode(to: encoder)
        case .mutation(let configuration):
            try configuration.encode(to: encoder)
        case .trajectory(let configuration):
            try configuration.encode(to: encoder)
        case .design(let configuration):
            try configuration.encode(to: encoder)
        }
    }
}

// MARK: - Build

public struct BuildGraderConfiguration: Sendable, Codable, Equatable {
    /// Path to an `.xcodeproj`, relative to the workspace root. Optional when
    /// the workspace root is unambiguous for `xcodebuild`.
    public var project: String?
    /// Path to an `.xcworkspace`, relative to the workspace root.
    public var workspace: String?
    public var scheme: String
    /// Build configuration, e.g. `Debug`.
    public var configuration: String?
    /// Explicit `-destination` value. When absent, the runner derives one from
    /// the task's simulator requirement.
    public var destination: String?

    public init(
        project: String? = nil,
        workspace: String? = nil,
        scheme: String,
        configuration: String? = nil,
        destination: String? = nil
    ) {
        self.project = project
        self.workspace = workspace
        self.scheme = scheme
        self.configuration = configuration
        self.destination = destination
    }
}

// MARK: - XCTest / XCUITest

public struct XCTestGraderConfiguration: Sendable, Codable, Equatable {
    public var project: String?
    public var workspace: String?
    public var scheme: String
    public var testPlan: String?
    /// Explicit test identifiers passed as `-only-testing:` entries,
    /// e.g. `CounterTests/testPersistence`.
    public var tests: [String]
    /// Test identifiers passed as `-skip-testing:` entries.
    public var skipTests: [String]
    public var destination: String?
    /// Workspace-relative paths deleted before the tests run, so a file the
    /// tests must produce cannot be satisfied by one the agent left behind.
    public var removeBefore: [String]
    /// The state the simulator is put into for the test run, and reset from
    /// afterwards. This is how a test is run on a folded or unfolded iPhone
    /// Duo: XCUITest has no API for the hinge, so the pose is the grader's to
    /// set, not the test's.
    public var deviceState: SimulatorDeviceState?

    public init(
        project: String? = nil,
        workspace: String? = nil,
        scheme: String,
        testPlan: String? = nil,
        tests: [String] = [],
        skipTests: [String] = [],
        destination: String? = nil,
        removeBefore: [String] = [],
        deviceState: SimulatorDeviceState? = nil
    ) {
        self.project = project
        self.workspace = workspace
        self.scheme = scheme
        self.testPlan = testPlan
        self.tests = tests
        self.skipTests = skipTests
        self.destination = destination
        self.removeBefore = removeBefore
        self.deviceState = deviceState
    }

    enum CodingKeys: String, CodingKey {
        case project, workspace, scheme, tests, destination
        case testPlan = "test_plan"
        case skipTests = "skip_tests"
        case removeBefore = "remove_before"
        case deviceState = "device_state"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        project = try container.decodeIfPresent(String.self, forKey: .project)
        workspace = try container.decodeIfPresent(String.self, forKey: .workspace)
        scheme = try container.decode(String.self, forKey: .scheme)
        testPlan = try container.decodeIfPresent(String.self, forKey: .testPlan)
        tests = try container.decodeIfPresent([String].self, forKey: .tests) ?? []
        skipTests = try container.decodeIfPresent([String].self, forKey: .skipTests) ?? []
        destination = try container.decodeIfPresent(String.self, forKey: .destination)
        removeBefore = try container.decodeIfPresent([String].self, forKey: .removeBefore) ?? []
        deviceState = try container.decodeIfPresent(SimulatorDeviceState.self, forKey: .deviceState)
        try deviceState?.validate()
    }
}

/// UI tests share the xcodebuild test configuration shape.
public typealias XCUITestGraderConfiguration = XCTestGraderConfiguration

// MARK: - File

public struct FileGraderConfiguration: Sendable, Codable, Equatable {
    public var assertions: [FileAssertion]

    public init(assertions: [FileAssertion]) {
        self.assertions = assertions
    }
}

/// A deterministic assertion about the final workspace state.
public struct FileAssertion: Sendable, Codable, Equatable {
    /// Workspace-relative path the assertion applies to. If `glob` is
    /// `true`, the path is treated as a glob pattern (a single `*` or
    /// `**` segment is supported, matching the conventional
    /// "subdirectory somewhere" use case).
    public var path: String
    /// Requires the file to exist (`true`) or not exist (`false`).
    public var exists: Bool?
    /// Requires the file contents to contain this literal substring.
    public var contains: String?
    /// Requires the file contents to match this regular expression.
    public var matches: String?
    /// Requires the run diff to include (`true`) or exclude (`false`) this path.
    public var changed: Bool?
    /// Requires the file to be at least this many bytes. Catches
    /// stub/empty deliverables without dictating content.
    public var minSize: Int?
    /// Requires the file to parse as JSON. `is_json` exists so the grader
    /// can verify a deliverable like `build-settings.json` is a real
    /// JSON dump and not a renamed text file.
    public var isJSON: Bool?
    /// Requires the file to carry the PNG signature. Screenshots are the one
    /// deliverable the benchmark checks that is not text, and `contains` and
    /// `matches` cannot see them: those read the file as UTF-8, which a real
    /// PNG is not, so an image can only ever be reported unreadable.
    public var isPNG: Bool?
    /// When `true`, `path` is a glob pattern rather than a literal
    /// path. The assertion matches if *any* file under the workspace
    /// matches the glob. Used for "this artifact must exist somewhere
    /// in the workspace" — outcome-focused, not location-prescriptive.
    public var glob: Bool?

    public init(
        path: String,
        exists: Bool? = nil,
        contains: String? = nil,
        matches: String? = nil,
        changed: Bool? = nil,
        minSize: Int? = nil,
        isJSON: Bool? = nil,
        isPNG: Bool? = nil,
        glob: Bool? = nil
    ) {
        self.path = path
        self.exists = exists
        self.contains = contains
        self.matches = matches
        self.changed = changed
        self.minSize = minSize
        self.isJSON = isJSON
        self.isPNG = isPNG
        self.glob = glob
    }

    enum CodingKeys: String, CodingKey {
        case path, exists, contains, matches, changed
        case minSize = "min_size"
        case isJSON = "is_json"
        case isPNG = "is_png"
        case glob
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        path = try container.decode(String.self, forKey: .path)
        exists = try container.decodeIfPresent(Bool.self, forKey: .exists)
        contains = try container.decodeIfPresent(String.self, forKey: .contains)
        matches = try container.decodeIfPresent(String.self, forKey: .matches)
        changed = try container.decodeIfPresent(Bool.self, forKey: .changed)
        minSize = try container.decodeIfPresent(Int.self, forKey: .minSize)
        isJSON = try container.decodeIfPresent(Bool.self, forKey: .isJSON)
        isPNG = try container.decodeIfPresent(Bool.self, forKey: .isPNG)
        glob = try container.decodeIfPresent(Bool.self, forKey: .glob)
    }
}

// MARK: - Runtime

public struct RuntimeGraderConfiguration: Sendable, Codable, Equatable {
    public var project: String?
    public var workspace: String?
    /// Scheme used to build the app before installing it on the simulator.
    /// When absent, the runtime grader expects a build grader to have produced
    /// products already is not supported in v1 — a scheme is required in
    /// practice and `validate` flags its absence.
    public var scheme: String?
    public var launch: RuntimeLaunchConfiguration
    public var mustNotCrash: Bool
    /// How long the launched process must survive, in seconds.
    public var observationSeconds: Int

    public init(
        project: String? = nil,
        workspace: String? = nil,
        scheme: String? = nil,
        launch: RuntimeLaunchConfiguration,
        mustNotCrash: Bool = true,
        observationSeconds: Int = 5
    ) {
        self.project = project
        self.workspace = workspace
        self.scheme = scheme
        self.launch = launch
        self.mustNotCrash = mustNotCrash
        self.observationSeconds = observationSeconds
    }

    enum CodingKeys: String, CodingKey {
        case project, workspace, scheme, launch
        case mustNotCrash = "must_not_crash"
        case observationSeconds = "observation_seconds"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        project = try container.decodeIfPresent(String.self, forKey: .project)
        workspace = try container.decodeIfPresent(String.self, forKey: .workspace)
        scheme = try container.decodeIfPresent(String.self, forKey: .scheme)
        launch = try container.decode(RuntimeLaunchConfiguration.self, forKey: .launch)
        mustNotCrash = try container.decodeIfPresent(Bool.self, forKey: .mustNotCrash) ?? true
        observationSeconds = try container.decodeIfPresent(Int.self, forKey: .observationSeconds) ?? 5
    }
}

public struct RuntimeLaunchConfiguration: Sendable, Codable, Equatable {
    public var bundleIdentifier: String

    public init(bundleIdentifier: String) {
        self.bundleIdentifier = bundleIdentifier
    }

    enum CodingKeys: String, CodingKey {
        case bundleIdentifier = "bundle_identifier"
    }
}

// MARK: - Xcodeproj

/// Grades Apple project configuration by what it *resolves to*, never by the
/// text of `project.pbxproj`.
///
/// `build_settings` are answered by `xcodebuild -showBuildSettings -json`.
/// `info_plist` and `bundle_contains` are answered by building the scheme into
/// the run's fresh derived data and reading the product bundle — so a hand-
/// edited pbxproj that does not actually take effect cannot pass.
public struct XcodeprojGraderConfiguration: Sendable, Codable, Equatable {
    public var project: String?
    public var workspace: String?
    public var scheme: String
    public var configuration: String?
    public var destination: String?
    public var buildSettings: [BuildSettingAssertion]
    public var infoPlist: [InfoPlistAssertion]
    /// Paths that must exist inside the built `.app`, relative to its root.
    public var bundleContains: [String]

    public init(
        project: String? = nil,
        workspace: String? = nil,
        scheme: String,
        configuration: String? = nil,
        destination: String? = nil,
        buildSettings: [BuildSettingAssertion] = [],
        infoPlist: [InfoPlistAssertion] = [],
        bundleContains: [String] = []
    ) {
        self.project = project
        self.workspace = workspace
        self.scheme = scheme
        self.configuration = configuration
        self.destination = destination
        self.buildSettings = buildSettings
        self.infoPlist = infoPlist
        self.bundleContains = bundleContains
    }

    /// True when nothing can be answered from the settings dump alone.
    public var requiresBuiltProduct: Bool {
        !infoPlist.isEmpty || !bundleContains.isEmpty
    }

    public var isEmpty: Bool {
        buildSettings.isEmpty && infoPlist.isEmpty && bundleContains.isEmpty
    }

    enum CodingKeys: String, CodingKey {
        case project, workspace, scheme, configuration, destination
        case buildSettings = "build_settings"
        case infoPlist = "info_plist"
        case bundleContains = "bundle_contains"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        project = try container.decodeIfPresent(String.self, forKey: .project)
        workspace = try container.decodeIfPresent(String.self, forKey: .workspace)
        scheme = try container.decode(String.self, forKey: .scheme)
        configuration = try container.decodeIfPresent(String.self, forKey: .configuration)
        destination = try container.decodeIfPresent(String.self, forKey: .destination)
        buildSettings = try container.decodeIfPresent([BuildSettingAssertion].self, forKey: .buildSettings) ?? []
        infoPlist = try container.decodeIfPresent([InfoPlistAssertion].self, forKey: .infoPlist) ?? []
        bundleContains = try container.decodeIfPresent([String].self, forKey: .bundleContains) ?? []
    }
}

/// An assertion about one resolved build setting.
public struct BuildSettingAssertion: Sendable, Codable, Equatable {
    public var key: String
    /// Exact string equality against the resolved value.
    public var equals: String?
    /// Regular expression the resolved value must match.
    public var matches: String?
    /// Requires the setting to be present (`true`) or absent/empty (`false`).
    public var exists: Bool?

    public init(key: String, equals: String? = nil, matches: String? = nil, exists: Bool? = nil) {
        self.key = key
        self.equals = equals
        self.matches = matches
        self.exists = exists
    }
}

/// An assertion about one key in the *built* product's `Info.plist`.
public struct InfoPlistAssertion: Sendable, Codable, Equatable {
    public var key: String
    public var equals: String?
    public var matches: String?
    public var exists: Bool?

    public init(key: String, equals: String? = nil, matches: String? = nil, exists: Bool? = nil) {
        self.key = key
        self.equals = equals
        self.matches = matches
        self.exists = exists
    }
}

// MARK: - UI flow

/// Drives the running app through FlowDeck and judges the screen it leaves.
///
/// The other graders ask `xcodebuild` a question. This one asks the device.
/// That is the point: rotation, system language, hardware buttons and the
/// accessibility tree of a live app are either awkward or impossible to reach
/// from an XCUITest, and two of them — orientation and language — have no
/// `simctl` primitive at all.
///
/// Verification stays deliberately plain. Run a batch of steps, optionally
/// press some hardware buttons, then make a handful of deterministic claims
/// about the resulting accessibility tree. No pixel comparison, no test target
/// for the agent to discover, and nothing describing the assertions anywhere
/// inside the workspace — they live here, in the task file, which the agent
/// never sees.
public struct UIFlowGraderConfiguration: Sendable, Codable, Equatable {
    public var project: String?
    public var workspace: String?
    /// Scheme built and installed before the flow runs.
    public var scheme: String
    /// Bundle identifier used to launch and terminate the app.
    public var bundleIdentifier: String
    /// Device state applied before launch and reset afterwards.
    public var deviceState: SimulatorDeviceState?
    /// Device state applied *after* the steps have run, before the final read.
    ///
    /// Rotating before launch and rotating a running app are different tests.
    /// A layout constant captured once at start-up is correct either way if the
    /// app is launched already rotated; it only goes wrong when the device
    /// turns underneath it. That second case is the one users hit.
    public var afterState: SimulatorDeviceState?
    /// Steps passed verbatim to `flowdeck ui simulator batch --steps`. Carried
    /// rather than modeled, so a new CLI action needs no harness change.
    public var steps: [JSONValue]
    /// Steps run once `after_state` is in place.
    ///
    /// Tapping a control while the device is rotated is a different act from
    /// tapping it upright: the element's frame is in display space and the HID
    /// event has to be delivered in the portrait-shaped buffer, so the
    /// coordinates are transformed by orientation on the way. `steps` cannot
    /// express that, because they run before the device has turned.
    public var afterSteps: [JSONValue]
    /// Hardware buttons pressed after the steps, over the Indigo HID path:
    /// `home`, `lock`, `app-switcher`, `siri`, `volumeup`, `volumedown`.
    public var buttons: [String]
    /// What must be true of the screen once the flow has finished.
    public var assertions: [UIFlowAssertion]
    /// Seconds to let the UI settle after the buttons before the final read.
    public var settleSeconds: Int
    /// Require the screen to render differently in light and dark appearance.
    ///
    /// The accessibility tree carries no colour, so a hardcoded palette used to
    /// be ungradeable. It does not need a reference image either: a screen
    /// reading semantic colours **looks different** in the two appearances, and
    /// one with its colours written in looks identical. The check is whether
    /// the two renderings differ at all.
    public var appearanceMustDiffer: Bool
    /// Element whose frame the appearance comparison is limited to.
    ///
    /// Without one the answer is dominated by the chrome around the subject: a
    /// navigation bar and page background adapt whatever the view in the middle
    /// does, so a hardcoded card still moves most of the screen.
    public var appearanceRegion: String?
    /// Precise drags run after the steps: swipe-to-delete on a particular row,
    /// or a drag-to-reorder, which needs a hold before it engages.
    public var gestures: [UIFlowGesture]
    /// Batch steps run after every precise gesture has completed.
    ///
    /// This is the observable sequence needed for flows such as deleting a row
    /// and then revealing another section. Keeping it explicit avoids judging
    /// an intermediate screen or pretending YAML key order controls execution.
    public var postGestureSteps: [JSONValue]
    /// Permission changes applied after the app is installed and before it is
    /// launched. `simctl privacy` needs the app on the device to name it.
    public var privacy: [UIFlowPrivacyChange]
    /// Wipe the app's container before launch, so it starts as a first run.
    public var clearState: Bool
    /// A deep link opened once the app is running.
    public var openURL: String?
    /// A push payload, workspace-relative, delivered after the steps.
    public var push: String?
    /// Send the app a memory warning after the steps.
    public var memoryWarning: Bool
    /// Uninstall and install again before the final read.
    ///
    /// The upgrade path. `relaunch` proves data survived a cold start on the
    /// same install; this proves it survived the app being replaced, which is
    /// where migration defects live.
    public var reinstall: Bool
    /// Terminate and launch the app again before the final read.
    ///
    /// The only way to ask whether something survived. A draft still on screen
    /// after the Home button proves nothing — the process is still alive and
    /// the value is still in memory. It has to come back from a cold start.
    public var relaunch: Bool

    public init(
        project: String? = nil,
        workspace: String? = nil,
        scheme: String,
        bundleIdentifier: String,
        deviceState: SimulatorDeviceState? = nil,
        afterState: SimulatorDeviceState? = nil,
        steps: [JSONValue] = [],
        afterSteps: [JSONValue] = [],
        buttons: [String] = [],
        assertions: [UIFlowAssertion] = [],
        settleSeconds: Int = 2,
        relaunch: Bool = false,
        gestures: [UIFlowGesture] = [],
        postGestureSteps: [JSONValue] = [],
        appearanceMustDiffer: Bool = false,
        appearanceRegion: String? = nil,
        privacy: [UIFlowPrivacyChange] = [],
        clearState: Bool = false,
        openURL: String? = nil,
        push: String? = nil,
        memoryWarning: Bool = false,
        reinstall: Bool = false
    ) {
        self.project = project
        self.workspace = workspace
        self.scheme = scheme
        self.bundleIdentifier = bundleIdentifier
        self.deviceState = deviceState
        self.afterState = afterState
        self.steps = steps
        self.afterSteps = afterSteps
        self.buttons = buttons
        self.assertions = assertions
        self.settleSeconds = settleSeconds
        self.relaunch = relaunch
        self.gestures = gestures
        self.postGestureSteps = postGestureSteps
        self.appearanceMustDiffer = appearanceMustDiffer
        self.appearanceRegion = appearanceRegion
        self.privacy = privacy
        self.clearState = clearState
        self.openURL = openURL
        self.push = push
        self.memoryWarning = memoryWarning
        self.reinstall = reinstall
    }

    enum CodingKeys: String, CodingKey {
        case project, workspace, scheme, steps, buttons, assertions, relaunch
        case privacy, push, reinstall, gestures
        case afterSteps = "after_steps"
        case postGestureSteps = "post_gesture_steps"
        case clearState = "clear_state"
        case appearanceMustDiffer = "appearance_must_differ"
        case appearanceRegion = "appearance_region"
        case openURL = "open_url"
        case memoryWarning = "memory_warning"
        case bundleIdentifier = "bundle_id"
        case deviceState = "device_state"
        case afterState = "after_state"
        case settleSeconds = "settle_seconds"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        project = try container.decodeIfPresent(String.self, forKey: .project)
        workspace = try container.decodeIfPresent(String.self, forKey: .workspace)
        scheme = try container.decode(String.self, forKey: .scheme)
        bundleIdentifier = try container.decode(String.self, forKey: .bundleIdentifier)
        deviceState = try container.decodeIfPresent(SimulatorDeviceState.self, forKey: .deviceState)
        afterState = try container.decodeIfPresent(SimulatorDeviceState.self, forKey: .afterState)
        steps = try container.decodeIfPresent([JSONValue].self, forKey: .steps) ?? []
        afterSteps = try container.decodeIfPresent([JSONValue].self, forKey: .afterSteps) ?? []
        buttons = try container.decodeIfPresent([String].self, forKey: .buttons) ?? []
        assertions = try container.decodeIfPresent([UIFlowAssertion].self, forKey: .assertions) ?? []
        settleSeconds = try container.decodeIfPresent(Int.self, forKey: .settleSeconds) ?? 2
        relaunch = try container.decodeIfPresent(Bool.self, forKey: .relaunch) ?? false
        privacy = try container.decodeIfPresent([UIFlowPrivacyChange].self, forKey: .privacy) ?? []
        gestures = try container.decodeIfPresent([UIFlowGesture].self, forKey: .gestures) ?? []
        postGestureSteps = try container.decodeIfPresent(
            [JSONValue].self, forKey: .postGestureSteps
        ) ?? []
        appearanceMustDiffer = try container.decodeIfPresent(
            Bool.self, forKey: .appearanceMustDiffer
        ) ?? false
        appearanceRegion = try container.decodeIfPresent(String.self, forKey: .appearanceRegion)
        clearState = try container.decodeIfPresent(Bool.self, forKey: .clearState) ?? false
        openURL = try container.decodeIfPresent(String.self, forKey: .openURL)
        push = try container.decodeIfPresent(String.self, forKey: .push)
        memoryWarning = try container.decodeIfPresent(Bool.self, forKey: .memoryWarning) ?? false
        reinstall = try container.decodeIfPresent(Bool.self, forKey: .reinstall) ?? false
    }

    public func validate() throws {
        guard !assertions.isEmpty || appearanceMustDiffer else {
            throw BenchmarkFailure.invalidTask(
                "A uiflow grader with no assertions cannot fail, so it grades nothing"
            )
        }
        for assertion in assertions { try assertion.validate() }
        try deviceState?.validate()
        try afterState?.validate()
        try UIFlowCommands.validate(privacy: privacy)
        try UIFlowCommands.validate(gestures: gestures)
        let known: Set<String> = ["home", "lock", "side-button", "app-switcher", "siri", "volumeup", "volumedown"]
        for button in buttons where !known.contains(button) {
            throw BenchmarkFailure.invalidTask(
                "uiflow has no hardware button '\(button)'. Valid: " + known.sorted().joined(separator: ", ")
            )
        }
    }
}

// MARK: - Mutation

/// One deliberate break, applied to the app the agent left behind.
public struct SourceMutation: Sendable, Codable, Equatable {
    /// Workspace-relative path to edit.
    public var path: String
    /// Literal text to find. Use this when the fixture owns the line.
    public var replace: String?
    /// A regular expression to find instead, with `$1` and friends available
    /// in `with`.
    ///
    /// This is the form to use when the agent authors the code being broken.
    /// A task that asks for a test without naming the accessibility
    /// identifiers leaves the agent free to choose them, and a literal
    /// mutation naming one from the fixture then matches nothing: the grader
    /// cannot run at all, and the model loses a task it may have solved.
    /// A pattern breaks whichever identifier the agent settled on.
    public var pattern: String?
    /// What to put in its place.
    public var with: String

    public init(path: String, replace: String, with: String) {
        self.init(path: path, replace: replace, pattern: nil, with: with)
    }

    public init(path: String, pattern: String, with: String) {
        self.init(path: path, replace: nil, pattern: pattern, with: with)
    }

    public init(path: String, replace: String?, pattern: String?, with: String) {
        self.path = path
        self.replace = replace
        self.pattern = pattern
        self.with = with
    }

    /// The mutated source, or `nil` when there was nothing here to break.
    ///
    /// `nil` is not a failure to report as a grading outcome: it means the
    /// check could not be performed, which the caller has to say out loud
    /// rather than resolve as a pass or a fail.
    public func apply(to source: String) throws -> String? {
        if let replace {
            guard source.contains(replace) else { return nil }
            return source.replacingOccurrences(of: replace, with: with)
        }
        guard let pattern else { return nil }
        let regex = try Self.regex(pattern, path: path)
        let range = NSRange(source.startIndex..., in: source)
        guard regex.firstMatch(in: source, range: range) != nil else { return nil }
        return regex.stringByReplacingMatches(
            in: source, range: range, withTemplate: with
        )
    }

    static func regex(_ pattern: String, path: String) throws -> NSRegularExpression {
        do {
            return try NSRegularExpression(pattern: pattern)
        } catch {
            throw BenchmarkFailure.invalidTask(
                "Mutation on \(path) has a pattern that is not a valid regular "
                    + "expression (\(pattern)): \(error.localizedDescription)"
            )
        }
    }
}

/// Proves the agent's tests actually test something.
///
/// On a task whose deliverable is a test, the agent writes the thing it is
/// graded by. `xcuitest` then runs whatever it wrote, and a test that launches
/// the app and asserts nothing passes exactly like a real one. The task looks
/// solved and nothing was verified.
///
/// The check is the one a person would do: break the behaviour the test claims
/// to cover, and see whether the test notices. A test that still passes against
/// a broken app was never testing that behaviour. The break is applied after
/// the agent has exited and reverted afterwards, so it never touches what the
/// other graders judge.
public struct MutationGraderConfiguration: Sendable, Codable, Equatable {
    public var project: String?
    public var workspace: String?
    public var scheme: String
    /// Test identifiers to run, as `-only-testing:` entries.
    public var tests: [String]
    public var skipTests: [String]
    /// The breaks to apply. All of them, together.
    public var mutations: [SourceMutation]
    public var destination: String?
    /// The simulator state both runs happen in, as on the test graders.
    public var deviceState: SimulatorDeviceState?

    public init(
        project: String? = nil,
        workspace: String? = nil,
        scheme: String,
        tests: [String] = [],
        skipTests: [String] = [],
        mutations: [SourceMutation],
        destination: String? = nil,
        deviceState: SimulatorDeviceState? = nil
    ) {
        self.project = project
        self.workspace = workspace
        self.scheme = scheme
        self.tests = tests
        self.skipTests = skipTests
        self.mutations = mutations
        self.destination = destination
        self.deviceState = deviceState
    }

    enum CodingKeys: String, CodingKey {
        case project, workspace, scheme, tests, mutations, destination
        case skipTests = "skip_tests"
        case deviceState = "device_state"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        project = try container.decodeIfPresent(String.self, forKey: .project)
        workspace = try container.decodeIfPresent(String.self, forKey: .workspace)
        scheme = try container.decode(String.self, forKey: .scheme)
        tests = try container.decodeIfPresent([String].self, forKey: .tests) ?? []
        skipTests = try container.decodeIfPresent([String].self, forKey: .skipTests) ?? []
        mutations = try container.decode([SourceMutation].self, forKey: .mutations)
        destination = try container.decodeIfPresent(String.self, forKey: .destination)
        deviceState = try container.decodeIfPresent(SimulatorDeviceState.self, forKey: .deviceState)
        try deviceState?.validate()
    }

    public func validate() throws {
        guard !mutations.isEmpty else {
            throw BenchmarkFailure.invalidTask(
                "A mutation grader with no mutations proves nothing"
            )
        }
        for mutation in mutations {
            switch (mutation.replace, mutation.pattern) {
            case (nil, nil):
                throw BenchmarkFailure.invalidTask(
                    "Mutation on \(mutation.path) says neither what text nor what pattern to break"
                )
            case (.some, .some):
                throw BenchmarkFailure.invalidTask(
                    "Mutation on \(mutation.path) gives both a literal and a pattern; use one"
                )
            case (.some(let literal), nil):
                guard literal != mutation.with else {
                    throw BenchmarkFailure.invalidTask(
                        "Mutation on \(mutation.path) replaces text with itself, so it breaks nothing"
                    )
                }
            case (nil, .some(let pattern)):
                // Compiled here rather than at grading time: a bad pattern
                // found mid-run costs the task and everything after it.
                _ = try SourceMutation.regex(pattern, path: mutation.path)
                guard pattern != mutation.with else {
                    throw BenchmarkFailure.invalidTask(
                        "Mutation on \(mutation.path) rewrites its pattern to itself, so it breaks nothing"
                    )
                }
            }
        }
    }
}

// MARK: - Trajectory

/// One claim about what the agent actually did, as the harness observed it.
public struct TrajectoryAssertion: Sendable, Codable, Equatable {
    /// A regular expression matched against each command the agent ran.
    public var commandMatches: String?
    /// The command must have been run at least this many times. Default 1.
    public var atLeast: Int?
    /// The command must never have been run.
    public var absent: Bool?

    public init(commandMatches: String? = nil, atLeast: Int? = nil, absent: Bool? = nil) {
        self.commandMatches = commandMatches
        self.atLeast = atLeast
        self.absent = absent
    }

    enum CodingKeys: String, CodingKey {
        case absent
        case commandMatches = "command_matches"
        case atLeast = "at_least"
    }
}

/// Grades what the agent did, not what it says it did.
///
/// Some deliverables are a file the agent writes: a test report, a screenshot,
/// a log of gestures it performed. Reading that file back proves only that a
/// file exists with the right words in it, and an agent can write those words
/// without ever running anything. The artifact is self-reported and no
/// assertion about its contents can fix that.
///
/// What is not self-reported is the trajectory. The harness spawns every
/// command the agent runs and records it, so "did it actually run the tests"
/// is answerable from evidence the agent never touched. Pairing the artifact
/// with the run that must have produced it is what makes these tasks gradeable
/// rather than merely checkable.
public struct TrajectoryGraderConfiguration: Sendable, Codable, Equatable {
    public var minCommands: Int?
    public var minBuildInvocations: Int?
    public var minTestInvocations: Int?
    public var assertions: [TrajectoryAssertion]

    public init(
        minCommands: Int? = nil,
        minBuildInvocations: Int? = nil,
        minTestInvocations: Int? = nil,
        assertions: [TrajectoryAssertion] = []
    ) {
        self.minCommands = minCommands
        self.minBuildInvocations = minBuildInvocations
        self.minTestInvocations = minTestInvocations
        self.assertions = assertions
    }

    enum CodingKeys: String, CodingKey {
        case assertions
        case minCommands = "min_commands"
        case minBuildInvocations = "min_build_invocations"
        case minTestInvocations = "min_test_invocations"
    }

    /// `assertions` is optional. A trajectory grader that asserts nothing about
    /// the commands still checks the run did not reach its result through a
    /// wrapper, which is the only claim it should be making about *how* the
    /// work was done.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        assertions = try container.decodeIfPresent([TrajectoryAssertion].self, forKey: .assertions) ?? []
        minCommands = try container.decodeIfPresent(Int.self, forKey: .minCommands)
        minBuildInvocations = try container.decodeIfPresent(Int.self, forKey: .minBuildInvocations)
        minTestInvocations = try container.decodeIfPresent(Int.self, forKey: .minTestInvocations)
    }

    public func validate() throws {
        // No clause is required. The grader always checks that the run did
        // not reach its result through a wrapper, and that check is the whole
        // reason to keep a trajectory grader on a task whose other assertions
        // have gone: what a deliverable says is worth nothing if the work
        // behind it was done by a tool the benchmark exists to exclude.
        //
        // Deliberately no "you must have run xcodebuild" clause any more.
        // That graded how the work was done, and two models can reach the
        // same correct outcome by different routes.
        for assertion in assertions {
            guard let pattern = assertion.commandMatches else {
                throw BenchmarkFailure.invalidTask("A trajectory assertion needs command_matches")
            }
            guard (try? NSRegularExpression(pattern: pattern)) != nil else {
                throw BenchmarkFailure.invalidTask("Not a valid regular expression: \(pattern)")
            }
        }
    }
}

// MARK: - Design

/// Launches the app, captures its first screen, and scores how closely the
/// picture matches a reference image the agent was handed.
///
/// This is the one grader whose answer is a number. Every other grader asks
/// whether the work was done; here the work is "make it look like this", and
/// two apps that both fall short are not equally far from it. The score is
/// the result. There is no pass mark: the grader reports failure only when
/// there is nothing of the design to score (no build, no launch, or a screen
/// no closer to the reference than a flat colour).
public struct DesignGraderConfiguration: Sendable, Codable, Equatable {
    public var project: String?
    public var workspace: String?
    public var scheme: String
    public var bundleIdentifier: String
    /// Workspace-relative path of the image the app has to match: a PNG, a
    /// JPEG, or the first page of a PDF, which is rasterised at the size of
    /// the captured screen.
    public var reference: String
    /// Seconds between launch and capture.
    public var settleSeconds: Int
    /// Parts of the screen left out of the comparison, each `"x,y,width,height"`
    /// as fractions of the screen. For what no app draws and the simulator
    /// does not draw the same way twice: the Dynamic Island cut-out.
    public var ignore: [String]
    /// The hinge pose of an iPhone Duo to capture in, as in `device_state`.
    /// The capture state itself (light appearance, pinned status bar) is not
    /// configurable: it is what makes two captures comparable.
    public var pose: String?
    /// Text the design shows, each of which must be readable in the running
    /// app's accessibility tree. A screen that is a picture of the design
    /// rather than the design has none of it, and scores 0.
    public var texts: [String]
    /// The feature-print distance at which a screen is a different screen and
    /// scores 0: the distance from this task's reference to the nearest other
    /// screen in its suite. `applebench design-score` prints the distances.
    public var zeroDistance: Double?
    /// Further captures on devices the agent was not handed a picture for.
    /// With any, the score is `primaryShare` of the handed-over device's
    /// fidelity and the rest the mean of these.
    public var variants: [Variant]

    /// The share of the score the handed-over device carries when the task
    /// has variants.
    public static let primaryShare = 0.7

    public struct Variant: Sendable, Codable, Equatable {
        /// A simulator device type name, e.g. `iPhone 17 Pro Max`.
        public var device: String
        /// The withheld reference for that device, relative to the fixture's
        /// withheld directory. It is never in the agent's workspace.
        public var reference: String
        public var ignore: [String]

        public init(device: String, reference: String, ignore: [String] = []) {
            self.device = device
            self.reference = reference
            self.ignore = ignore
        }

        enum CodingKeys: String, CodingKey { case device, reference, ignore }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            device = try container.decode(String.self, forKey: .device)
            reference = try container.decode(String.self, forKey: .reference)
            ignore = try container.decodeIfPresent([String].self, forKey: .ignore) ?? []
        }
    }

    public init(
        project: String? = nil,
        workspace: String? = nil,
        scheme: String,
        bundleIdentifier: String,
        reference: String,
        settleSeconds: Int = 5,
        ignore: [String] = [],
        pose: String? = nil,
        texts: [String] = [],
        variants: [Variant] = [],
        zeroDistance: Double? = nil
    ) {
        self.zeroDistance = zeroDistance
        self.texts = texts
        self.variants = variants
        self.project = project
        self.workspace = workspace
        self.scheme = scheme
        self.bundleIdentifier = bundleIdentifier
        self.reference = reference
        self.settleSeconds = settleSeconds
        self.ignore = ignore
        self.pose = pose
    }

    enum CodingKeys: String, CodingKey {
        case project, workspace, scheme, reference, ignore, pose, texts, variants
        case zeroDistance = "zero_distance"
        case bundleIdentifier = "bundle_id"
        case settleSeconds = "settle_seconds"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        project = try container.decodeIfPresent(String.self, forKey: .project)
        workspace = try container.decodeIfPresent(String.self, forKey: .workspace)
        scheme = try container.decode(String.self, forKey: .scheme)
        bundleIdentifier = try container.decode(String.self, forKey: .bundleIdentifier)
        reference = try container.decode(String.self, forKey: .reference)
        settleSeconds = try container.decodeIfPresent(Int.self, forKey: .settleSeconds) ?? 5
        ignore = try container.decodeIfPresent([String].self, forKey: .ignore) ?? []
        pose = try container.decodeIfPresent(String.self, forKey: .pose)
        texts = try container.decodeIfPresent([String].self, forKey: .texts) ?? []
        variants = try container.decodeIfPresent([Variant].self, forKey: .variants) ?? []
        zeroDistance = try container.decodeIfPresent(Double.self, forKey: .zeroDistance)
    }

    /// The ignored regions as numbers, or `nil` for one that is not four
    /// fractions describing a rectangle inside the screen.
    public static func region(_ text: String) -> (Double, Double, Double, Double)? {
        let parts = text.split(separator: ",").map { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 4, let x = parts[0], let y = parts[1], let width = parts[2], let height = parts[3],
              x >= 0, y >= 0, width > 0, height > 0, x + width <= 1, y + height <= 1
        else { return nil }
        return (x, y, width, height)
    }

    public func validate() throws {
        try SimulatorDeviceState(pose: pose).validate()
        if let zeroDistance, zeroDistance <= 0 {
            throw BenchmarkFailure.invalidTask("design zero_distance \(zeroDistance) must be above 0")
        }
        for text in ignore + variants.flatMap(\.ignore) where Self.region(text) == nil {
            throw BenchmarkFailure.invalidTask(
                "design ignore '\(text)' is not x,y,width,height as fractions of the screen"
            )
        }
        let allowed = ["png", "jpg", "jpeg", "pdf"]
        let fileExtension = (reference as NSString).pathExtension.lowercased()
        guard allowed.contains(fileExtension) else {
            throw BenchmarkFailure.invalidTask(
                "design reference '\(reference)' is not a PNG, JPEG or PDF"
            )
        }
    }
}
