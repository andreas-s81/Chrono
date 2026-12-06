import ChronoCore
import Foundation

/// Days 3 to 9 December 2026 are Thursday to Wednesday; today is the 9th.
var mondayFirst: Calendar {
    var calendar = berlin
    calendar.firstWeekday = 2
    return calendar
}

/// A working week: 8 hours Monday to Friday, none on the weekend, for `days` days back from 9 December.
func weekdayTargets(back days: Int = 400, hours: Int = 8) -> [DayKey: Duration] {
    var targets: [DayKey: Duration] = [:]
    for offset in 0..<days {
        guard let day = decDay(9).adding(days: -offset), let weekday = day.weekday else { continue }
        targets[day] = weekday == .saturday || weekday == .sunday ? .zero : .hours(hours)
    }
    return targets
}

func aggregates(
    _ entries: [TimeEntry], range: AnalyticsRange = .sevenDays, today: DayKey = decDay(9),
    targets: [DayKey: Duration] = weekdayTargets(), daysOff: Set<DayKey> = [], previousWholeTotal: Duration = .zero,
    previousLastDay: [TimeEntry] = [], tagOrder: [Tag.ID] = [], calendar: Calendar = mondayFirst
) -> AnalyticsAggregates {
    AnalyticsAggregates(
        AnalyticsInput(
            period: .make(range, today: today), entries: entries, previousWholeTotal: previousWholeTotal,
            previousLastDay: previousLastDay, targets: targets, daysOff: daysOff, tagOrder: tagOrder),
        calendar: calendar)
}

/// An entry of `hours` hours starting at 09:00 on a day of December 2026.
func workday(_ day: Int, hours: Double, from hour: Int = 9, tags: [Tag.ID] = []) -> TimeEntry {
    timelineEntry("work", dec(day, hour), dec(day, hour).addingTimeInterval(hours * 3_600), tags: tags)
}
