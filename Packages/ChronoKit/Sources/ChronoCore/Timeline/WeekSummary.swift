import Foundation

/// The figures of one week (spec timeline D1, D14–D16).
public struct WeekSummary: Sendable, Equatable {
    public var days: [DayKey]
    public var logged: Duration = .zero
    public var perDay: [DayKey: Duration] = [:]
    /// An entry counts in full for each of its tags.
    public var perTag: [Tag.ID: Duration] = [:]
    /// Time of entries without a tag.
    public var untagged: Duration = .zero
    public var targets: [DayKey: Duration] = [:]
    public var target: Duration = .zero
    /// Against the week before; `nil` when that had nothing to compare with, or this week hasn't begun.
    public var change: Duration?
    /// Logged per day, over the days with a target that have begun and aren't marked as days off (spec analytics D18).
    public var average: Duration?

    public init(days: [DayKey] = []) {
        self.days = days
    }

    /// Logged over target; zero without a target.
    public var fraction: Double {
        target > .zero ? logged / target : 0
    }

    /// `fraction` held to 0…1, for a bar that can't overfill.
    public var filledFraction: Double { min(max(fraction, 0), 1) }

    /// `entries` must hold at least those that start in this week or the one before.
    public static func make(
        week: [DayKey], entries: [TimeEntry], session: ActiveSession?, targets: [DayKey: Duration],
        daysOff: Set<DayKey> = [], at now: Date, calendar: Calendar
    ) -> WeekSummary {
        var summary = WeekSummary(days: week)
        summary.targets = targets.filter { week.contains($0.key) }
        summary.target = summary.targets.values.reduce(.zero, +)
        for row in LogRow.all(entries: entries, session: session) {
            let day = DayKey(row.startedAt, calendar: calendar)
            guard week.contains(day) else { continue }
            let active = row.activeDuration(at: now)
            summary.logged += active
            summary.perDay[day, default: .zero] += active
            for tag in row.tagIDs { summary.perTag[tag, default: .zero] += active }
            if row.tagIDs.isEmpty { summary.untagged += active }
        }
        let today = DayKey(now, calendar: calendar)
        let counted = week.filter {
            $0 <= today && summary.targets[$0, default: .zero] > .zero && !daysOff.contains($0)
        }
        if !counted.isEmpty {
            summary.average = counted.reduce(.zero) { $0 + summary.perDay[$1, default: .zero] } / counted.count
        }
        let before = previous(week: week, entries: entries, at: now, calendar: calendar)
        summary.change = before > .zero ? summary.logged - before : nil
        return summary
    }

    /// What the week before had counted by the same moment; all of it once this week is over.
    private static func previous(week: [DayKey], entries: [TimeEntry], at now: Date, calendar: Calendar)
        -> Duration
    {
        let before = week.compactMap { $0.adding(days: -week.count) }
        guard let current = TimelineSpan.interval(of: week, calendar: calendar), now >= current.start,
            let interval = TimelineSpan.interval(of: before, calendar: calendar),
            // The same wall-clock time, also across a daylight-saving change.
            let sameMoment = calendar.date(byAdding: .day, value: -week.count, to: now)
        else { return .zero }
        let isOver = now >= current.end
        return entries.filter { EntryRules.startsIn($0, interval) }.reduce(.zero) {
            $0 + (isOver ? $1.activeDuration : TimerRules.activeDuration(of: $1, upTo: sameMoment))
        }
    }
}

extension LogRow {
    /// Every entry, and the session if there is one.
    public static func all(entries: [TimeEntry], session: ActiveSession?) -> [LogRow] {
        entries.map(LogRow.entry) + [session].compactMap(\.self).map(LogRow.session)
    }
}
