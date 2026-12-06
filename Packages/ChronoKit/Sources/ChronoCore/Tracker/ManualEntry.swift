import Foundation

/// Why an entry typed by hand can't be saved (spec tracker D14, D15).
public enum ManualEntryProblem: Error, Equatable, Sendable {
    case endNotAfterStart
    case inFuture
    /// Less active time than `TimerRules.minimumCommittable`.
    case tooShort
}

/// Defaults and checks for entries typed by hand.
public enum ManualEntry {
    /// Ends now rounded down to 5 minutes and starts 30 minutes before, never before today's midnight; if that
    /// leaves under 5 minutes, midnight until now (D15).
    public static func defaultSpan(at now: Date, calendar: Calendar) -> (start: Date, end: Date) {
        let midnight = calendar.startOfDay(for: now)
        let minute = calendar.dateInterval(of: .minute, for: now)?.start ?? now
        let past = calendar.component(.minute, from: minute) % TrackerLimits.manualEntryStepMinutes
        let end = calendar.date(byAdding: .minute, value: -past, to: minute) ?? minute
        let step = calendar.date(byAdding: .minute, value: TrackerLimits.manualEntryStepMinutes, to: midnight)
        guard let step, end >= step else { return (midnight, minute) }
        let start = calendar.date(byAdding: .minute, value: -TrackerLimits.manualEntryMinutes, to: end) ?? end
        return (max(start, midnight), end)
    }

    /// The first reason a new entry from `startedAt` to `endedAt` can't be saved.
    public static func problem(startedAt: Date, endedAt: Date, pauses: [Pause], at now: Date)
        -> ManualEntryProblem?
    {
        guard endedAt > startedAt else { return .endNotAfterStart }
        guard endedAt <= now else { return .inFuture }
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
