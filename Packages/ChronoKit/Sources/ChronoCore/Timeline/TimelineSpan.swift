import Foundation

/// How much of the calendar the timeline shows.
public enum TimelineScope: String, CaseIterable, Sendable {
    case day, week, month
}

/// The days a view shows, and moving between them (spec timeline D2, D18–D20).
public enum TimelineSpan {
    public static func days(_ scope: TimelineScope, around day: DayKey, calendar: Calendar) -> [DayKey] {
        switch scope {
        case .day:
            return [day]
        case .week:
            guard let noon = day.noon(in: calendar) else { return [] }
            return DailyTarget.week(containing: noon, calendar: calendar)
        case .month:
            guard let noon = day.noon(in: calendar),
                let numbers = gregorian(calendar).range(of: .day, in: .month, for: noon)
            else { return [] }
            return numbers.map { DayKey(year: day.year, month: day.month, day: $0) }
        }
    }

    /// `day` moved by `count` days, weeks or months; a month move keeps within a shorter month.
    public static func moved(_ day: DayKey, by count: Int, scope: TimelineScope, calendar: Calendar) -> DayKey {
        let unit: Calendar.Component =
            switch scope {
            case .day: .day
            case .week: .weekOfYear
            case .month: .month
            }
        let gregorian = gregorian(calendar)
        guard let noon = day.noon(in: calendar), let date = gregorian.date(byAdding: unit, value: count, to: noon)
        else { return day }
        return DayKey(date, calendar: calendar)
    }

    /// From the first day's midnight to the midnight after the last.
    public static func interval(of days: [DayKey], calendar: Calendar) -> DateInterval? {
        guard let first = days.first?.noon(in: calendar), let after = days.last?.adding(days: 1)?.noon(in: calendar)
        else { return nil }
        return DateInterval(start: calendar.startOfDay(for: first), end: calendar.startOfDay(for: after))
    }

    /// `DayKey` counts in the Gregorian calendar, in the given calendar's time zone.
    static func gregorian(_ calendar: Calendar) -> Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }
}
