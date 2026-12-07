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

/// Logged time against the target over some counted days (spec schedule D25): a day, a month, or the days before.
public struct OvertimeTally: Equatable, Sendable {
    public var logged: Duration
    public var target: Duration

    public init(logged: Duration, target: Duration) {
        self.logged = logged
        self.target = target
    }

    public static let zero = OvertimeTally(logged: .zero, target: .zero)

    /// Logged minus target: above zero is overtime, below zero time owed.
    public var overtime: Duration { logged - target }

    static func + (lhs: OvertimeTally, rhs: OvertimeTally) -> OvertimeTally {
        OvertimeTally(logged: lhs.logged + rhs.logged, target: lhs.target + rhs.target)
    }
}

/// One calendar month of the balance (spec analytics D21). `tally` is `nil` when none of its days is counted.
public struct MonthOvertime: Equatable, Sendable, Identifiable {
    public let year: Int
    public let month: Int
    public let tally: OvertimeTally?

    public init(year: Int, month: Int, tally: OvertimeTally?) {
        self.year = year
        self.month = month
        self.tally = tally
    }

    /// The month's first day, which also names it.
    public var firstDay: DayKey { DayKey(year: year, month: month, day: 1) }
    public var id: DayKey { firstDay }
}

/// The balance split into the last months and what was counted before them (spec analytics D21, D23).
public struct OvertimeBreakdown: Equatable, Sendable {
    /// Oldest first, ending with the month of `today`.
    public let months: [MonthOvertime]
    /// The counted days before the first month; `nil` when there are none.
    public let earlier: OvertimeTally?

    public init(months: [MonthOvertime], earlier: OvertimeTally?) {
        self.months = months
        self.earlier = earlier
    }

    public static let empty = OvertimeBreakdown(months: [], earlier: nil)
}

extension OvertimeRules {
    /// Each counted day's logged time and target, by the same rules as `accrued` (an entry counts on the day it
    /// starts; a day without entries has logged zero).
    public static func tallies(
        entries: [TimeEntry], targets: [DayKey: Duration], days: ClosedRange<DayKey>, calendar: Calendar
    ) -> [DayKey: OvertimeTally] {
        var result: [DayKey: OvertimeTally] = [:]
        var day: DayKey? = days.lowerBound
        while let current = day, current <= days.upperBound {
            result[current] = OvertimeTally(logged: .zero, target: targets[current] ?? .zero)
            day = current.adding(days: 1)
        }
        for entry in entries {
            let start = DayKey(entry.startedAt, calendar: calendar)
            if days.contains(start) { result[start]?.logged += entry.activeDuration }
        }
        return result
    }

    /// The last `count` calendar months ending with the month of `today`, and the counted days before them.
    /// Seed + earlier + the months' overtime = the balance.
    public static func months(
        tallies: [DayKey: OvertimeTally], today: DayKey, count: Int, calendar: Calendar
    ) -> OvertimeBreakdown {
        let firsts = monthStarts(endingWith: today, count: count, calendar: calendar)
        guard let oldest = firsts.first else { return .empty }
        var byMonth: [DayKey: OvertimeTally] = [:]
        var earlier: OvertimeTally?
        for (day, tally) in tallies {
            if day < oldest {
                earlier = (earlier ?? .zero) + tally
            } else {
                let first = DayKey(year: day.year, month: day.month, day: 1)
                byMonth[first] = (byMonth[first] ?? .zero) + tally
            }
        }
        let months = firsts.map { MonthOvertime(year: $0.year, month: $0.month, tally: byMonth[$0]) }
        return OvertimeBreakdown(months: months, earlier: earlier)
    }

    /// The first days of `count` months, oldest first, the last one in `today`'s month.
    private static func monthStarts(endingWith today: DayKey, count: Int, calendar: Calendar) -> [DayKey] {
        guard let anchor = DayKey(year: today.year, month: today.month, day: 1).noon(in: calendar) else { return [] }
        return (0..<max(count, 0)).reversed().compactMap { back in
            calendar.date(byAdding: .month, value: -back, to: anchor).map { DayKey($0, calendar: calendar) }
        }
    }
}
