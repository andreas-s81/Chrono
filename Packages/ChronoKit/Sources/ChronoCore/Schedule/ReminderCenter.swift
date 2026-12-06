/// Whether Chrono may show notifications.
public enum ReminderAuthorization: Sendable, Equatable {
    case notDetermined
    case authorized
    case denied
}

/// Delivers break reminders and the idle prompt (spec schedule D11, D13, D14). The system adapter uses
/// notifications; `FakeReminderCenter` records calls.
public protocol ReminderCenter: Sendable {
    func authorization() async -> ReminderAuthorization
    /// Asks the user, if they haven't been asked. Only ever called from a user action (D14).
    func requestAuthorization() async -> ReminderAuthorization
    /// Schedules exactly these reminders, cancelling any other.
    func replacePlanned(with reminders: [PlannedReminder]) async
    func showIdlePrompt(_ prompt: IdlePrompt) async
    func withdrawIdlePrompt() async
    /// The choices made on the notification.
    func idleAnswers() -> AsyncStream<IdleAnswer>
}

/// One notification's text.
public struct ReminderText: Sendable, Equatable {
    public let title: String
    public let body: String

    public init(title: String, body: String) {
        self.title = title
        self.body = body
    }
}

/// The words of the notifications, handed to the system adapter by the composition root so every string lives in a
/// String Catalog.
public struct ReminderWording: Sendable {
    public let breakReminder: @Sendable (BreakRhythm) -> ReminderText
    public let idlePrompt: @Sendable (IdlePrompt) -> ReminderText
    public let actionTitle: @Sendable (IdleChoice) -> String

    public init(
        breakReminder: @escaping @Sendable (BreakRhythm) -> ReminderText,
        idlePrompt: @escaping @Sendable (IdlePrompt) -> ReminderText,
        actionTitle: @escaping @Sendable (IdleChoice) -> String
    ) {
        self.breakReminder = breakReminder
        self.idlePrompt = idlePrompt
        self.actionTitle = actionTitle
    }
}
