import Foundation

/// What a category of the donut stands for (spec analytics D8).
public enum AnalyticsCategory: Hashable, Sendable {
    case tag(Tag.ID)
    case noTag
}

/// What the analytics screen reads from the stores, finished entries only (spec analytics D15).
public struct AnalyticsInput: Sendable {
    public var period: AnalyticsPeriod
    /// Entries loaded for `AnalyticsPeriod.entryInterval`.
    public var entries: [TimeEntry]
    /// The previous period's whole days, from `EntryStore.totals(startingIn:)`.
    public var previousWholeTotal: Duration
    /// The entries starting on the previous period's last day, cut at the same moment.
    public var previousLastDay: [TimeEntry]
    /// Each day's target. A marked day counts as a day off whatever its target is, so `daysOff` zeroes it here: the
    /// streak, consistency, compliance, average and trend all read "no target" as "not a working day" (spec schedule D26–D31
    /// D9). The overtime balance does not come from analytics, so a time off in lieu still costs its target there.
    public var targets: [DayKey: Duration]
    /// Tags in sidebar order, archived ones included.
    public var tagOrder: [Tag.ID]

    public init(
        period: AnalyticsPeriod, entries: [TimeEntry], previousWholeTotal: Duration, previousLastDay: [TimeEntry],
        targets: [DayKey: Duration], daysOff: Set<DayKey> = [], tagOrder: [Tag.ID]
    ) {
        self.period = period
        self.entries = entries
        self.previousWholeTotal = previousWholeTotal
        self.previousLastDay = previousLastDay
        self.targets = targets.reduce(into: targets) { result, entry in
            if daysOff.contains(entry.key) { result[entry.key] = .zero }
        }
        self.tagOrder = tagOrder
    }
}

/// What finished entries add up to, before the clock and the running session are applied. It is built when the
/// stores emit; every figure is read from it by `report(session:at:calendar:)` (spec analytics "View model").
public struct AnalyticsAggregates: Sendable, Equatable {
    let period: AnalyticsPeriod
    let tally: AnalyticsTally
    let previousWholeTotal: Duration
    let previousLastDay: [TimeEntry]
    let targets: [DayKey: Duration]
    let tagOrder: [Tag.ID]

    public init(_ input: AnalyticsInput, calendar: Calendar) {
        period = input.period
        previousWholeTotal = input.previousWholeTotal
        // Entries that began the evening before are in the previous whole days' total already.
        let lastDay = input.period.previousLastInterval(calendar: calendar)
        previousLastDay = input.previousLastDay.filter { entry in
            lastDay.map { EntryRules.startsIn(entry, $0) } ?? false
        }
        targets = input.targets
        tagOrder = input.tagOrder
        var tally = AnalyticsTally()
        for entry in input.entries {
            tally.add(entry, period: input.period, tagOrder: input.tagOrder, calendar: calendar)
        }
        self.tally = tally
    }
}

/// Active time per start day, per step of the day and per category, over the loaded entries.
struct AnalyticsTally: Sendable, Equatable {
    var perDay: [DayKey: Duration] = [:]
    /// Active time in each 30 minute step of the wall-clock day, over the range's days.
    var bins = Array(repeating: Duration.zero, count: AnalyticsLimits.binsPerDay)
    var categories: [AnalyticsCategory: Duration] = [:]
    /// The first day with an entry (D0).
    var firstDay: DayKey?

    mutating func add(_ entry: TimeEntry, period: AnalyticsPeriod, tagOrder: [Tag.ID], calendar: Calendar) {
        let day = DayKey(entry.startedAt, calendar: calendar)
        perDay[day, default: .zero] += entry.activeDuration
        firstDay = min(firstDay ?? day, day)
        guard let first = period.days.first, day >= first, day <= period.today else { return }
        categories[Self.category(of: entry, order: tagOrder), default: .zero] += entry.activeDuration
        addBins(of: entry, calendar: calendar)
    }

    /// The entry's first tag in sidebar order, or none.
    static func category(of entry: TimeEntry, order: [Tag.ID]) -> AnalyticsCategory {
        func rank(_ id: Tag.ID) -> Int { order.firstIndex(of: id) ?? Int.max }
        return entry.tagIDs.min { rank($0) < rank($1) }.map(AnalyticsCategory.tag) ?? .noTag
    }

    /// Spreads the entry's active time over the steps it was tracked in: its span without the pauses, scaled to
    /// its active time (a v1 entry or an unplaced lunch deduction has time without a placed interval).
    private mutating func addBins(of entry: TimeEntry, calendar: Calendar) {
        let segments = Self.activeSegments(of: entry)
        let placed = segments.reduce(0.0) { $0 + $1.duration }
        guard placed > 0 else { return }
        let scale = min(1, (entry.activeDuration / .seconds(1)) / placed)
        for segment in segments {
            var cursor = segment.start
            while cursor < segment.end {
                let parts = calendar.dateComponents([.hour, .minute, .second], from: cursor)
                let minutes = (parts.hour ?? 0) * ClockUnits.minutesPerHour + (parts.minute ?? 0)
                let seconds = minutes * ClockUnits.secondsPerMinute + (parts.second ?? 0)
                let step = AnalyticsLimits.binMinutes * ClockUnits.secondsPerMinute
                let bin = min(seconds / step, AnalyticsLimits.binsPerDay - 1)
                let next = min(segment.end, cursor.addingTimeInterval(TimeInterval(step - seconds % step)))
                bins[bin] += .seconds(next.timeIntervalSince(cursor) * scale)
                cursor = next
            }
        }
    }

    private static func activeSegments(of entry: TimeEntry) -> [DateInterval] {
        var segments: [DateInterval] = []
        var cursor = entry.startedAt
        for pause in entry.pauses.sorted(by: { $0.startedAt < $1.startedAt }) {
            if pause.startedAt > cursor { segments.append(DateInterval(start: cursor, end: pause.startedAt)) }
            cursor = max(cursor, pause.endedAt)
        }
        if entry.endedAt > cursor { segments.append(DateInterval(start: cursor, end: entry.endedAt)) }
        return segments
    }
}

extension TimeEntry {
    /// The running session as an entry ending at `now`: what it would log if stopped then.
    public static func snapshot(of session: ActiveSession, at now: Date) -> TimeEntry {
        TimeEntry(
            title: session.title, startedAt: session.firstStartedAt,
            endedAt: TimerRules.end(of: session, at: now),
            activeDuration: TimerRules.activeDuration(of: session, at: now), notes: session.notes,
            tagIDs: session.tagIDs, pauses: session.pauses)
    }
}
