import Foundation

/// Which holidays count in a region, and what a country's data offers (spec schedule D15, D19).
public enum HolidayRules {
    /// Whether `holiday` applies: nationwide, or listing the region's subdivision.
    public static func applies(_ holiday: PublicHoliday, in region: HolidayRegion) -> Bool {
        guard let codes = holiday.subdivisionCodes else { return true }
        return region.subdivisionCode.map(codes.contains) ?? false
    }

    public static func applicable(_ holidays: [PublicHoliday], in region: HolidayRegion) -> [PublicHoliday] {
        holidays.filter { applies($0, in: region) }.sorted { ($0.day, $0.name) < ($1.day, $1.name) }
    }

    /// The region codes found in a country's data, sorted and without repeats.
    public static func subdivisions(in holidays: [PublicHoliday]) -> [String] {
        Set(holidays.flatMap { $0.subdivisionCodes ?? [] }).sorted()
    }
}

/// Everything besides the settings that decides a day's target.
public struct TargetAdjustments: Sendable, Equatable {
    /// Days that are a holiday in the chosen region.
    public var holidays: Set<DayKey>
    /// Per-day targets set by hand (D20).
    public var overrides: [DayKey: Duration]
    /// Days marked as days off (spec schedule D27).
    public var daysOff: [DayKey: DayOffKind]

    public init(
        holidays: Set<DayKey> = [], overrides: [DayKey: Duration] = [:], daysOff: [DayKey: DayOffKind] = [:]
    ) {
        self.holidays = holidays
        self.overrides = overrides
        self.daysOff = daysOff
    }
}

/// The one rule for "what is the target for this day?".
public enum DailyTarget {
    /// Zero on a vacation or sick day, whatever else says (spec schedule D27); otherwise `unmarkedTarget`, which time off
    /// in lieu keeps.
    public static func target(
        on day: DayKey, settings: ScheduleSettings, adjustments: TargetAdjustments, firstWeekday: Int
    ) -> Duration {
        if adjustments.daysOff[day]?.zeroesTarget == true { return .zero }
        return unmarkedTarget(on: day, settings: settings, adjustments: adjustments, firstWeekday: firstWeekday)
    }

    /// What the day's target would be without a marker: the override if there is one (D20); else zero on a holiday
    /// when the quota adjusts (D15); else the weekday's target.
    public static func unmarkedTarget(
        on day: DayKey, settings: ScheduleSettings, adjustments: TargetAdjustments, firstWeekday: Int
    ) -> Duration {
        if let override = adjustments.overrides[day] { return override }
        if settings.holidays.adjustsQuota && adjustments.holidays.contains(day) { return .zero }
        guard let weekday = day.weekday else { return .zero }
        return WorkweekRules.dailyTargets(of: settings, firstWeekday: firstWeekday)[weekday] ?? .zero
    }

    /// The target, marker and holiday flag of `day`.
    public static func status(
        on day: DayKey, settings: ScheduleSettings, adjustments: TargetAdjustments, firstWeekday: Int
    ) -> DayStatus {
        DayStatus(
            target: target(on: day, settings: settings, adjustments: adjustments, firstWeekday: firstWeekday),
            kind: adjustments.daysOff[day], isPublicHoliday: adjustments.holidays.contains(day))
    }

    /// The seven days of the calendar week containing `date`.
    public static func week(containing date: Date, calendar: Calendar) -> [DayKey] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return [] }
        let first = DayKey(week.start, calendar: calendar)
        return (0..<Weekday.allCases.count).compactMap { first.adding(days: $0) }
    }

    /// The sum of the week's daily targets.
    public static func weeklyTarget(
        containing date: Date, settings: ScheduleSettings, adjustments: TargetAdjustments, calendar: Calendar
    ) -> Duration {
        week(containing: date, calendar: calendar).reduce(.zero) { sum, day in
            sum + target(on: day, settings: settings, adjustments: adjustments, firstWeekday: calendar.firstWeekday)
        }
    }
}
