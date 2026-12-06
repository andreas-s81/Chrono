import Foundation

/// The days a range covers and the period it is compared with (spec analytics D1, D3, D15).
public struct AnalyticsPeriod: Sendable, Equatable {
    public let range: AnalyticsRange
    /// From the range's first day to today.
    public let days: [DayKey]
    /// The period before: as many days directly before (the year to date: the same dates a year earlier).
    public let previousDays: [DayKey]

    public init(range: AnalyticsRange, days: [DayKey], previousDays: [DayKey]) {
        self.range = range
        self.days = days
        self.previousDays = previousDays
    }

    public var today: DayKey { days.last ?? previousDays.last ?? DayKey(year: 1970, month: 1, day: 1) }

    /// The previous period's whole days, without the last one, which is only compared up to the same moment.
    public var previousWholeDays: [DayKey] { Array(previousDays.dropLast()) }
    public var previousLastDay: DayKey? { previousDays.last }

    public static func make(_ range: AnalyticsRange, today: DayKey) -> AnalyticsPeriod {
        let first: DayKey
        let previousFirst: DayKey
        let previousLast: DayKey
        if let length = range.length {
            first = today.adding(days: 1 - length) ?? today
            previousFirst = today.adding(days: 1 - 2 * length) ?? first
            previousLast = first.adding(days: -1) ?? first
        } else {
            first = DayKey(year: today.year, month: 1, day: 1)
            previousFirst = DayKey(year: today.year - 1, month: 1, day: 1)
            previousLast = sameDate(inYear: today.year - 1, as: today)
        }
        return AnalyticsPeriod(
            range: range, days: run(from: first, through: today),
            previousDays: run(from: previousFirst, through: previousLast))
    }

    /// 29 February has no match in a common year: the 28th stands in.
    private static func sameDate(inYear year: Int, as day: DayKey) -> DayKey {
        let candidate = DayKey(year: year, month: day.month, day: day.day)
        return candidate.adding(days: 0).map { $0 == candidate ? candidate : DayKey(year: year, month: 2, day: 28) }
            ?? candidate
    }

    private static func run(from first: DayKey, through last: DayKey) -> [DayKey] {
        var days: [DayKey] = []
        var day = first
        // At most a leap year and a day; a bad pair of dates can't loop.
        while day <= last, days.count <= AnalyticsLimits.streakLookbackDays, let next = day.adding(days: 1) {
            days.append(day)
            day = next
        }
        return days
    }

    /// Midnight of the first day to midnight after today.
    public func interval(calendar: Calendar) -> DateInterval? {
        TimelineSpan.interval(of: days, calendar: calendar)
    }

    /// Where finished entries are loaded from: the range or the streak's lookback, whichever starts earlier (D15).
    public func entryInterval(calendar: Calendar) -> DateInterval? {
        guard let lookback = today.adding(days: 1 - AnalyticsLimits.streakLookbackDays),
            let first = days.first
        else { return nil }
        return TimelineSpan.interval(of: [min(first, lookback)] + [today], calendar: calendar)
    }

    /// The previous period's whole days (D3), for `EntryStore.totals(startingIn:)`.
    public func previousWholeInterval(calendar: Calendar) -> DateInterval? {
        TimelineSpan.interval(of: previousWholeDays, calendar: calendar)
    }

    /// The previous period's last day, whose entries are cut at the same moment.
    public func previousLastInterval(calendar: Calendar) -> DateInterval? {
        previousLastDay.flatMap { TimelineSpan.interval(of: [$0], calendar: calendar) }
    }

    /// The time on the previous period's last day that matches `now` on today (same wall-clock time).
    public func sameMoment(as now: Date, calendar: Calendar) -> Date? {
        guard let day = previousLastDay?.noon(in: calendar) else { return nil }
        let time = calendar.dateComponents([.hour, .minute, .second], from: now)
        return calendar.date(
            bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: time.second ?? 0, of: day)
    }
}
