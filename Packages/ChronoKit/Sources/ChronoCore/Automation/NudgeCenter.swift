import Foundation

/// The evening nudge, planned ahead for one session (spec automation D5).
public struct PlannedNudge: Sendable, Equatable {
    /// The session's `firstStartedAt`: the answer counts for that session only.
    public let session: Date
    public let fireAt: Date
    public let title: String
    /// The session's active time when the nudge fires, for its text.
    public let activeAtFire: Duration

    public init(session: Date, fireAt: Date, title: String, activeAtFire: Duration) {
        self.session = session
        self.fireAt = fireAt
        self.title = title
        self.activeAtFire = activeAtFire
    }
}

/// What the user chose on a nudge (D3, D5).
public enum NudgeAnswer: Sendable, Equatable {
    case morningStart
    case morningNotToday
    /// Stop the session that started at `session`.
    case eveningStop(session: Date)
    /// Keep Running, or the evening nudge dismissed.
    case eveningKeepRunning(session: Date)
}

/// A command from outside that was refused, for the notification that says why (D10).
public enum RefusedCommand: Sendable, Equatable {
    case url(AutomationURLError)
    case command(AutomationError)
}

/// Shows the nudges and the notices of refused commands (ChronoSystem: UserNotifications; Fakes: recorder).
/// Permission is shared with `ReminderCenter`: one app, one authorization.
public protocol NudgeCenter: Sendable {
    func showMorningNudge() async
    func withdrawMorningNudge() async
    /// Schedules exactly this evening nudge, cancelling any other; `nil` cancels.
    func replaceEveningNudge(with nudge: PlannedNudge?) async
    func reportRefused(_ refusal: RefusedCommand) async
    func answers() -> AsyncStream<NudgeAnswer>
}

/// One nudge's text.
public typealias NudgeText = ReminderText

/// The words of the nudges, handed to the system adapter by the composition root so the strings live in a String
/// Catalog.
public struct NudgeWording: Sendable {
    public let morning: NudgeText
    public let morningStart: String
    public let morningNotToday: String
    public let evening: @Sendable (PlannedNudge) -> NudgeText
    public let eveningStop: String
    public let eveningKeepRunning: String
    public let refused: @Sendable (RefusedCommand) -> NudgeText

    public init(
        morning: NudgeText, morningStart: String, morningNotToday: String,
        evening: @escaping @Sendable (PlannedNudge) -> NudgeText, eveningStop: String, eveningKeepRunning: String,
        refused: @escaping @Sendable (RefusedCommand) -> NudgeText
    ) {
        self.morning = morning
        self.morningStart = morningStart
        self.morningNotToday = morningNotToday
        self.evening = evening
        self.eveningStop = eveningStop
        self.eveningKeepRunning = eveningKeepRunning
        self.refused = refused
    }
}
