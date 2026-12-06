import Foundation

/// Where a new entry goes when it comes from the timeline rather than from typed times (spec timeline D8, D11,
/// D17). `nil` means there is nowhere before now for it.
public enum EntryPlacement {
    private static let minutesPerHour = ClockUnits.minutesPerHour
    private static let minutesPerDay = ClockUnits.minutesPerDay

    /// A drag between two hours of `day`, in either direction: snapped outwards to the step, at least one step, and
    /// cut at now.
    public static func dragged(
        on day: DayKey, from: Double, to: Double, stepMinutes: Int, at now: Date, calendar: Calendar
    ) -> DateInterval? {
        let step = max(1, stepMinutes)
        func minutes(_ hour: Double) -> Double {
            min(max(hour * Double(minutesPerHour), 0), Double(minutesPerDay))
        }
        let low = Int((minutes(min(from, to)) / Double(step)).rounded(.down)) * step
        let first = min(low, minutesPerDay - step)
        let high = Int((minutes(max(from, to)) / Double(step)).rounded(.up)) * step
        let last = min(max(high, first + step), minutesPerDay)
        guard let start = date(on: day, minutes: first, calendar: calendar),
            let end = date(on: day, minutes: last, calendar: calendar)
        else { return nil }
        return interval(from: start, to: min(end, wholeMinute(now, calendar: calendar)))
    }

    /// Right after the original and as long; ending now when that would reach past it.
    public static func duplicate(of entry: TimeEntry, at now: Date, calendar: Calendar) -> DateInterval? {
        let length = entry.endedAt.timeIntervalSince(entry.startedAt)
        let latest = wholeMinute(now, calendar: calendar)
        let end = min(entry.endedAt.addingTimeInterval(length), latest)
        return interval(from: end.addingTimeInterval(-length), to: end)
    }

    /// What a preset needs to know about its day.
    public struct DayContext: Sendable {
        public var entries: [TimeEntry]
        public var coreStart: TimeOfDay

        public init(entries: [TimeEntry], coreStart: TimeOfDay) {
            self.entries = entries
            self.coreStart = coreStart
        }
    }

    /// Today: ending now, not before midnight. A past day: after its last entry, or at the core window's start.
    public static func preset(
        on day: DayKey, length: Duration, context: DayContext, at now: Date, calendar: Calendar
    ) -> DateInterval? {
        let today = DayKey(now, calendar: calendar)
        let latest = wholeMinute(now, calendar: calendar)
        let seconds = length / .seconds(1)
        guard day <= today, let midnight = date(on: day, minutes: 0, calendar: calendar) else { return nil }
        if day == today {
            return interval(from: max(midnight, latest.addingTimeInterval(-seconds)), to: latest)
        }
        let lastEnd = context.entries.filter { DayKey($0.startedAt, calendar: calendar) == day }.map(\.endedAt).max()
        guard let start = lastEnd ?? date(on: day, minutes: context.coreStart.minutes, calendar: calendar) else {
            return nil
        }
        return interval(from: start, to: min(start.addingTimeInterval(seconds), latest))
    }

    /// `nil` when it would be too short to keep.
    private static func interval(from start: Date, to end: Date) -> DateInterval? {
        guard end > start, Duration.between(start, end) >= TimerRules.minimumCommittable else { return nil }
        return DateInterval(start: start, end: end)
    }

    private static func wholeMinute(_ date: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .minute, for: date)?.start ?? date
    }

    /// The wall-clock time `minutes` after midnight on `day`; a whole day's worth is the next midnight.
    private static func date(on day: DayKey, minutes: Int, calendar: Calendar) -> Date? {
        if minutes >= minutesPerDay {
            return day.adding(days: 1).flatMap { date(on: $0, minutes: minutes - minutesPerDay, calendar: calendar) }
        }
        return TimelineSpan.gregorian(calendar).date(
            from: DateComponents(
                year: day.year, month: day.month, day: day.day, hour: minutes / minutesPerHour,
                minute: minutes % minutesPerHour))
    }
}
