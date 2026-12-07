import Foundation

/// The Nudges card's two switches (spec automation D13). Stored under `automation.nudges`.
public struct NudgeSettings: Codable, Sendable, Equatable {
    public var morning: Bool
    public var evening: Bool

    public init(morning: Bool, evening: Bool) {
        self.morning = morning
        self.evening = evening
    }

    /// Both on (D13).
    public static let defaults = NudgeSettings(morning: true, evening: true)

    /// The stored switches; missing or unreadable means both on, and an unreadable value is reported so the caller
    /// can log it. A bad value stays stored until the user changes a switch.
    public static func load(from store: any SettingsStore) async -> (settings: NudgeSettings, isUnreadable: Bool) {
        do {
            return (try await store.value(NudgeSettings.self, for: .automationNudges) ?? defaults, false)
        } catch {
            return (defaults, true)
        }
    }
}

extension SettingKey {
    public static let automationNudges = SettingKey("automation.nudges")
    /// The day the morning nudge was last shown (D2), so a relaunch doesn't show it again.
    public static let morningNudgeShown = SettingKey("automation.morningNudgeShown")
}

/// When the morning nudge may appear (D2).
public enum MorningNudge {
    /// How long before the core window starts an unlock already counts.
    public static let earlyLead = Duration.hours(1)
}

/// When the evening nudge fires (D5).
public enum EveningNudge {
    /// How long after the core window ends a running session is nudged.
    public static let grace = Duration.minutes(30)
}

extension TimeOfDay {
    /// This time of day on `day`, in `calendar`'s time zone.
    public func date(on day: DayKey, calendar: Calendar) -> Date? {
        calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: hour, minute: minute))
    }
}

/// Everything the morning nudge depends on at one moment (D2).
public struct MorningNudgeState: Sendable, Equatable {
    public var now: Date
    public var today: DayStatus
    public var hasSession: Bool
    public var loggedToday: Bool
    /// The day the nudge was last shown.
    public var lastNudged: DayKey?
    public var window: CoreWindow
    public var isEnabled: Bool

    public init(
        now: Date, today: DayStatus, hasSession: Bool, loggedToday: Bool, lastNudged: DayKey?, window: CoreWindow,
        isEnabled: Bool
    ) {
        self.now = now
        self.today = today
        self.hasSession = hasSession
        self.loggedToday = loggedToday
        self.lastNudged = lastNudged
        self.window = window
        self.isEnabled = isEnabled
    }
}

public enum MorningNudgeRules {
    /// Whether an unlock, wake or launch at `state.now` shows the morning nudge (D2).
    public static func shouldNudge(_ state: MorningNudgeState, calendar: Calendar) -> Bool {
        let day = DayKey(state.now, calendar: calendar)
        guard state.isEnabled, !state.today.isOff, !state.hasSession, !state.loggedToday, state.lastNudged != day,
            let start = state.window.start.date(on: day, calendar: calendar),
            let end = state.window.end.date(on: day, calendar: calendar)
        else { return false }
        return state.now >= start.addingTimeInterval(-Double(MorningNudge.earlyLead.wholeSeconds)) && state.now < end
    }
}

/// A Keep Running answer: no more evening nudges for that session on that day (D5).
public struct EveningDismissal: Sendable, Equatable {
    public let session: Date
    public let day: DayKey

    public init(session: Date, day: DayKey) {
        self.session = session
        self.day = day
    }
}

public enum EveningNudgePlanner {
    /// The evening nudge for `session` today, or `nil`: none for a paused session, after the time has passed, after
    /// Keep Running, or with the switch off (D5).
    public static func plan(
        session: ActiveSession?, window: CoreWindow, isEnabled: Bool, dismissed: EveningDismissal?, now: Date,
        calendar: Calendar
    ) -> PlannedNudge? {
        guard isEnabled, let session, session.isRunning else { return nil }
        let day = DayKey(now, calendar: calendar)
        guard dismissed != EveningDismissal(session: session.firstStartedAt, day: day),
            let end = window.end.date(on: day, calendar: calendar)
        else { return nil }
        let fireAt = end.addingTimeInterval(Double(EveningNudge.grace.wholeSeconds))
        guard fireAt > now else { return nil }
        return PlannedNudge(
            session: session.firstStartedAt, fireAt: fireAt, title: session.title,
            activeAtFire: TimerRules.activeDuration(of: session, at: fireAt))
    }
}
