import Foundation

/// The overtime balance (spec schedule D25): what was logged beyond the targets, day by day.
public enum OvertimeRules {
    /// The days the balance counts: from the day of the first entry through yesterday. `nil` before that.
    public static func days(entries: [TimeEntry], today: DayKey, calendar: Calendar) -> ClosedRange<DayKey>? {
        guard let first = entries.map(\.startedAt).min(), let yesterday = today.adding(days: -1) else { return nil }
        let start = DayKey(first, calendar: calendar)
        return start <= yesterday ? start...yesterday : nil
    }

    /// Logged minus target, summed over `days`. An entry counts on the day it starts, as everywhere else (D21); a
    /// day without entries counts its whole target as missed, a day without a target its whole logged time as extra.
    public static func accrued(
        entries: [TimeEntry], targets: [DayKey: Duration], days: ClosedRange<DayKey>, calendar: Calendar
    ) -> Duration {
        var logged: [DayKey: Duration] = [:]
        for entry in entries {
            let day = DayKey(entry.startedAt, calendar: calendar)
            if days.contains(day) { logged[day, default: .zero] += entry.activeDuration }
        }
        var balance = Duration.zero
        var day: DayKey? = days.lowerBound
        while let current = day, current <= days.upperBound {
            balance += (logged[current] ?? .zero) - (targets[current] ?? .zero)
            day = current.adding(days: 1)
        }
        return balance
    }
}
