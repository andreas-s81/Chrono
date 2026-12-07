import Foundation

/// Why an entry typed by hand can't be saved (spec tracker D14, D15).
public enum ManualEntryProblem: Error, Equatable, Sendable {
    case endNotAfterStart
    case inFuture
    /// The entry would run over the session in progress, whose span would cut it when the session is logged
    /// (spec tracker D15a).
    case overRunningSession
    /// Less active time than `TimerRules.minimumCommittable`.
    case tooShort
}

/// Defaults and checks for entries typed by hand.
public enum ManualEntry {
    /// Ends now rounded down to 5 minutes and starts 30 minutes before, never before today's midnight; if that
    /// leaves under 5 minutes, midnight until now (D15).
    public static func defaultSpan(at now: Date, calendar: Calendar) -> (start: Date, end: Date) {
        let midnight = calendar.startOfDay(for: now)
        let minute = EntryPlacement.wholeMinute(now, calendar: calendar)
        let end = roundedDownToStep(minute, calendar: calendar)
        let step = calendar.date(byAdding: .minute, value: TrackerLimits.manualEntryStepMinutes, to: midnight)
        guard let step, end >= step else { return (midnight, minute) }
        let start = calendar.date(byAdding: .minute, value: -TrackerLimits.manualEntryMinutes, to: end) ?? end
        return (max(start, midnight), end)
    }

    /// Like `defaultSpan(at:calendar:)`, but while a session runs it ends where the session starts (rounded down to
    /// 5 minutes), because a span ending now would lie inside it. With no room before the session, or a session from
    /// an earlier day, it is the usual default and the editor shows the refusal (spec tracker D15a).
    public static func defaultSpan(at now: Date, beforeSessionStarting start: Date?, calendar: Calendar)
        -> (start: Date, end: Date)
    {
        let midnight = calendar.startOfDay(for: now)
        guard let start, start >= midnight else { return defaultSpan(at: now, calendar: calendar) }
        let end = roundedDownToStep(EntryPlacement.wholeMinute(start, calendar: calendar), calendar: calendar)
        let first = calendar.date(byAdding: .minute, value: -TrackerLimits.manualEntryMinutes, to: end) ?? end
        let from = max(first, midnight)
        let room = Duration.between(from, end)
        guard room >= .minutes(TrackerLimits.manualEntryStepMinutes) else {
            return defaultSpan(at: now, calendar: calendar)
        }
        return (from, end)
    }

    /// `minute` moved back to the last multiple of the 5-minute step.
    private static func roundedDownToStep(_ minute: Date, calendar: Calendar) -> Date {
        let past = calendar.component(.minute, from: minute) % TrackerLimits.manualEntryStepMinutes
        return calendar.date(byAdding: .minute, value: -past, to: minute) ?? minute
    }

    /// Whether an entry from `startedAt` to `endedAt` runs over `session`, whose span lasts from its start to now.
    public static func runsOver(_ session: ActiveSession?, startedAt: Date, endedAt: Date, at now: Date) -> Bool {
        guard let session else { return false }
        return startedAt < max(now, session.firstStartedAt) && endedAt > session.firstStartedAt
    }

    /// The first reason a new entry from `startedAt` to `endedAt` can't be saved.
    public static func problem(
        startedAt: Date, endedAt: Date, pauses: [Pause], at now: Date, runningSession: ActiveSession? = nil
    ) -> ManualEntryProblem? {
        guard endedAt > startedAt else { return .endNotAfterStart }
        guard endedAt <= now else { return .inFuture }
        if runsOver(runningSession, startedAt: startedAt, endedAt: endedAt, at: now) { return .overRunningSession }
        let active = Duration.between(startedAt, endedAt) - pauses.totalDuration
        return active < TimerRules.minimumCommittable ? .tooShort : nil
    }

    /// A new entry whose active time is its span less its pauses.
    public static func entry(
        title: String, startedAt: Date, endedAt: Date, tagIDs: [Tag.ID], notes: String?, pauses: [Pause] = []
    ) -> TimeEntry {
        let active = Duration.between(startedAt, endedAt) - pauses.totalDuration
        return TimeEntry(
            title: title, startedAt: startedAt, endedAt: endedAt,
            activeDuration: max(.zero, .seconds(active.components.seconds)), notes: notes, tagIDs: tagIDs,
            pauses: pauses)
    }
}
