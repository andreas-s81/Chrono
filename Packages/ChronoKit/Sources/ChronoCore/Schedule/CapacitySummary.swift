import Foundation

/// A holiday on a working day, and the hours it takes off the week (zero when the quota doesn't adjust).
public struct ObservedHoliday: Sendable, Equatable, Identifiable {
    public let holiday: PublicHoliday
    public let removed: Duration

    public var id: DayKey { holiday.day }

    public init(holiday: PublicHoliday, removed: Duration) {
        self.holiday = holiday
        self.removed = removed
    }
}

/// The screen's "Upcoming Observed Days": holidays from `today` on that fall on an active day.
public enum UpcomingHolidays {
    /// - Parameter holidays: the holidays already filtered to the region.
    public static func next(
        _ count: Int, from today: DayKey, holidays: [PublicHoliday], settings: ScheduleSettings, firstWeekday: Int
    ) -> [ObservedHoliday] {
        let targets = WorkweekRules.dailyTargets(of: settings, firstWeekday: firstWeekday)
        var seen: Set<DayKey> = []
        let upcoming = holidays.sorted { $0.day < $1.day }.compactMap { holiday -> ObservedHoliday? in
            guard holiday.day >= today, let weekday = holiday.day.weekday, settings.activeDays.contains(weekday),
                seen.insert(holiday.day).inserted
            else { return nil }
            let removed = settings.holidays.adjustsQuota ? targets[weekday] ?? .zero : .zero
            return ObservedHoliday(holiday: holiday, removed: removed)
        }
        return Array(upcoming.prefix(count))
    }
}

/// The four capacity tiles (spec schedule "CapacitySummary", D8).
public struct CapacitySummary: Sendable, Equatable {
    public let weeklyTarget: Duration
    public let activeDayCount: Int
    /// The average active day.
    public let dailyPace: Duration
    public let isEven: Bool
    public let nextHoliday: ObservedHoliday?
    /// The week number of `nextHoliday` in the injected calendar (its `firstWeekday` and
    /// `minimumDaysInFirstWeek`), the same weeks the rest of Chrono uses (spec timeline D2).
    public let nextHolidayWeek: Int?
    /// Break time in an average day: whole work-and-rest cycles times the rest; zero with break reminders off.
    public let dailyRest: Duration

    public static func make(
        settings: ScheduleSettings, holidays: [PublicHoliday], today: DayKey, calendar: Calendar
    ) -> CapacitySummary {
        let pace = WorkweekRules.averageDay(of: settings)
        let next = UpcomingHolidays.next(
            1, from: today, holidays: holidays, settings: settings, firstWeekday: calendar.firstWeekday
        ).first
        let rest = settings.automation.rhythm.cycle.map { cycle in
            Duration.seconds(pace.wholeSeconds / (cycle.work + cycle.rest).wholeSeconds * cycle.rest.wholeSeconds)
        }
        return CapacitySummary(
            weeklyTarget: settings.weeklyTarget, activeDayCount: settings.activeDays.count, dailyPace: pace,
            isEven: settings.distribution == .even, nextHoliday: next,
            nextHolidayWeek: next.flatMap { $0.holiday.day.noon(in: calendar) }
                .map { calendar.component(.weekOfYear, from: $0) },
            dailyRest: rest ?? .zero)
    }
}
