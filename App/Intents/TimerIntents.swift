import AppIntents
import ChronoCore
import ChronoFeatures

/// Starts a session, switching from a running one (spec automation D8, D11).
struct StartTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Timer"
    static let description = IntentDescription("Starts tracking in Chrono. A running session is logged first.")
    static let openAppWhenRun = false

    @Parameter(title: "Title") var sessionTitle: String?
    @Parameter(title: "Tag") var tag: TagEntity?
    @Dependency private var context: IntentContext

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let tags = tag.map { [TagReference($0.name)] } ?? []
        let outcome = try await context.run(.start(title: sessionTitle, tags: tags))
        return .result(dialog: "\(AutomationNotifications.dialog(for: outcome))")
    }
}

/// Logs the session, or asks about lunch in the menu bar first (D7).
struct StopTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Stop Timer"
    static let description = IntentDescription("Logs the session Chrono is tracking.")
    static let openAppWhenRun = false

    @Dependency private var context: IntentContext

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = try await context.run(.stop)
        return .result(dialog: "\(AutomationNotifications.dialog(for: outcome))")
    }
}

struct PauseTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Pause Timer"
    static let description = IntentDescription("Pauses the session Chrono is tracking.")
    static let openAppWhenRun = false

    @Dependency private var context: IntentContext

    func perform() async throws -> some IntentResult {
        _ = try await context.run(.pause)
        return .result()
    }
}

struct ResumeTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Resume Timer"
    static let description = IntentDescription("Resumes the paused session.")
    static let openAppWhenRun = false

    @Dependency private var context: IntentContext

    func perform() async throws -> some IntentResult {
        _ = try await context.run(.resume)
        return .result()
    }
}

struct ToggleTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Pause or Resume Timer"
    static let description = IntentDescription("Pauses a running session or resumes a paused one.")
    static let openAppWhenRun = false

    @Dependency private var context: IntentContext

    func perform() async throws -> some IntentResult {
        _ = try await context.run(.toggle)
        return .result()
    }
}

/// The current session, so a shortcut can branch on it (D8). Fails when nothing is tracked.
struct CurrentSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Current Session"
    static let description = IntentDescription("Returns the session Chrono is tracking: title, tags, time and state.")
    static let openAppWhenRun = false

    @Dependency private var context: IntentContext

    func perform() async throws -> some IntentResult & ReturnsValue<SessionEntity> {
        let summary: SessionSummary?
        do {
            summary = try await context.commands.summary()
        } catch {
            throw IntentFailure(message: AutomationNotifications.reason(error))
        }
        guard let summary else { throw IntentFailure(message: AutomationNotifications.nothingTracked) }
        return .result(value: SessionEntity(summary))
    }
}

/// The current session as Shortcuts sees it.
struct SessionEntity: TransientAppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Session"

    @Property(title: "Title") var title: String
    @Property(title: "Tags") var tags: [String]
    @Property(title: "Active Minutes") var activeMinutes: Int
    @Property(title: "Running") var isRunning: Bool

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(AutomationNotifications.name(title))")
    }

    init() {
        title = ""
        tags = []
        activeMinutes = 0
        isRunning = false
    }

    init(_ summary: SessionSummary) {
        self.init()
        title = summary.title
        tags = summary.tagNames
        activeMinutes = Int(summary.active.wholeMinutes)
        isRunning = summary.isRunning
    }
}
