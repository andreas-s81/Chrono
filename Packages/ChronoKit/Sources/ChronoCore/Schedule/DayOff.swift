import Foundation

/// The kinds of day you did not work (spec schedule D27). A marker is a whole day.
///
/// Vacation and sick days lower what is expected of you to 0. Time off in lieu keeps what is expected, so the day is
/// paid out of the overtime balance (schedule D25) without any extra maths.
public enum DayOffKind: String, Codable, Sendable, CaseIterable, Hashable {
    case vacation
    case sick
    case timeOffInLieu

    /// Whether the day's expected hours drop to 0 (D2).
    public var zeroesTarget: Bool { self != .timeOffInLieu }
}

/// A day marked as a day off.
public struct DayOff: Codable, Sendable, Hashable {
    public var day: DayKey
    public var kind: DayOffKind

    public init(day: DayKey, kind: DayOffKind) {
        self.day = day
        self.kind = kind
    }
}

/// Everything the app shows or counts about one day's expectation (spec schedule D29).
public struct DayStatus: Sendable, Equatable {
    /// The hours expected that day, after markers, overrides and holidays.
    public var target: Duration
    /// The marker on that day, if any.
    public var kind: DayOffKind?
    /// The day is a public holiday in the chosen region, whether or not it lowers the target.
    public var isPublicHoliday: Bool
    /// The holiday's name, "Christmas Day", when the service knows it; two holidays on one day are joined.
    public var holidayName: String?

    public init(
        target: Duration, kind: DayOffKind? = nil, isPublicHoliday: Bool = false, holidayName: String? = nil
    ) {
        self.target = target
        self.kind = kind
        self.isPublicHoliday = isPublicHoliday
        self.holidayName = holidayName
    }

    /// Whether the day is left out of streaks, averages and goals: any marker, or no target at all.
    public var isOff: Bool { kind != nil || target == .zero }
}

/// Why a day in a range can't be marked (D3).
public enum DaySkipReason: Sendable, Equatable {
    /// Not a working day of the week.
    case notWorkday
    /// A public holiday that already lowers the target.
    case publicHoliday
    /// A day whose target was set to 0 by hand.
    case noTarget
}

/// A run of marked days of one kind, as the Days Off card lists them (D7).
public struct DayOffRow: Sendable, Equatable, Identifiable {
    public var kind: DayOffKind
    public var first: DayKey
    public var last: DayKey
    /// Marked days in the run.
    public var count: Int

    public var id: DayKey { first }
}

/// The day-off rules, pure.
public enum DayOffRules {
    /// Whether a day may be marked: its target **without** a marker is above 0 (D3).
    public static func canMark(
        _ day: DayKey, settings: ScheduleSettings, adjustments: TargetAdjustments, firstWeekday: Int
    ) -> Bool {
        skipReason(day, settings: settings, adjustments: adjustments, firstWeekday: firstWeekday) == nil
    }

    /// `nil` when the day can be marked, otherwise why not.
    public static func skipReason(
        _ day: DayKey, settings: ScheduleSettings, adjustments: TargetAdjustments, firstWeekday: Int
    ) -> DaySkipReason? {
        guard
            DailyTarget.unmarkedTarget(
                on: day, settings: settings, adjustments: adjustments, firstWeekday: firstWeekday) == .zero
        else { return nil }
        if let override = adjustments.overrides[day], override == .zero { return .noTarget }
        if settings.holidays.adjustsQuota && adjustments.holidays.contains(day) { return .publicHoliday }
        return .notWorkday
    }

    /// The days of `range` split into those that can be marked and those that can't, with the reason (D7).
    public static func expand(
        _ range: ClosedRange<DayKey>, settings: ScheduleSettings, adjustments: TargetAdjustments, firstWeekday: Int
    ) -> (markable: [DayKey], skipped: [(day: DayKey, reason: DaySkipReason)]) {
        var markable: [DayKey] = []
        var skipped: [(day: DayKey, reason: DaySkipReason)] = []
        var current: DayKey? = range.lowerBound
        while let day = current, day <= range.upperBound {
            if let reason = skipReason(day, settings: settings, adjustments: adjustments, firstWeekday: firstWeekday) {
                skipped.append((day, reason))
            } else {
                markable.append(day)
            }
            current = day.adding(days: 1)
        }
        return (markable, skipped)
    }

    /// Runs of marked days of one kind. Two marked days belong to one run when every day between them is one that
    /// `canMark` refuses (a weekend, a public holiday), so "Mon 3 Aug – Fri 14 Aug" is one row of 10 days.
    public static func rows(
        _ daysOff: [DayKey: DayOffKind], isSkippable: (DayKey) -> Bool
    ) -> [DayOffRow] {
        var rows: [DayOffRow] = []
        for day in daysOff.keys.sorted() {
            guard let kind = daysOff[day] else { continue }
            if var row = rows.last, row.kind == kind, bridges(from: row.last, to: day, isSkippable: isSkippable) {
                row.last = day
                row.count += 1
                rows[rows.count - 1] = row
            } else {
                rows.append(DayOffRow(kind: kind, first: day, last: day, count: 1))
            }
        }
        return rows
    }

    /// How many marked days of each kind fall in `year`.
    public static func counts(_ daysOff: [DayKey: DayOffKind], in year: Int) -> [DayOffKind: Int] {
        var counts: [DayOffKind: Int] = [:]
        for (day, kind) in daysOff where day.year == year { counts[kind, default: 0] += 1 }
        return counts
    }

    private static func bridges(from last: DayKey, to next: DayKey, isSkippable: (DayKey) -> Bool) -> Bool {
        var current = last.adding(days: 1)
        while let day = current, day < next {
            if !isSkippable(day) { return false }
            current = day.adding(days: 1)
        }
        return current != nil
    }
}
