import Foundation

/// One day of the month grid (spec timeline D19).
public struct MonthDay: Sendable, Equatable, Identifiable {
    public let day: DayKey
    public let logged: Duration
    public let target: Duration
    /// The marker on the day, if any (spec schedule D30).
    public let dayOff: DayOffKind?
    /// The first few tags used that day, in sidebar order.
    public let tagIDs: [Tag.ID]

    public var id: DayKey { day }
    public var reachedTarget: Bool { dayOff == nil && target > .zero && logged >= target }
}

public enum MonthSummary {
    public struct Input: Sendable {
        public var entries: [TimeEntry]
        public var session: ActiveSession?
        public var targets: [DayKey: Duration]
        public var daysOff: [DayKey: DayOffKind]
        /// Every tag id, in sidebar order.
        public var tagOrder: [Tag.ID]

        public init(
            entries: [TimeEntry], session: ActiveSession?, targets: [DayKey: Duration],
            daysOff: [DayKey: DayOffKind] = [:], tagOrder: [Tag.ID]
        ) {
            self.entries = entries
            self.session = session
            self.targets = targets
            self.daysOff = daysOff
            self.tagOrder = tagOrder
        }
    }

    public static func days(_ days: [DayKey], input: Input, at now: Date, calendar: Calendar) -> [MonthDay] {
        let rows = Dictionary(grouping: LogRow.all(entries: input.entries, session: input.session)) {
            DayKey($0.startedAt, calendar: calendar)
        }
        return days.map { day in
            let own = rows[day] ?? []
            let used = Set(own.flatMap(\.tagIDs))
            return MonthDay(
                day: day, logged: own.reduce(.zero) { $0 + $1.activeDuration(at: now) },
                target: input.targets[day] ?? .zero, dayOff: input.daysOff[day],
                tagIDs: Array(input.tagOrder.filter(used.contains).prefix(TimelineLimits.monthTagDots)))
        }
    }

    /// The empty cells before `first` so it lands in its weekday's column.
    public static func leadingBlanks(before first: DayKey, calendar: Calendar) -> Int {
        guard let noon = first.noon(in: calendar) else { return 0 }
        let weekdays = Weekday.allCases.count
        let weekday = TimelineSpan.gregorian(calendar).component(.weekday, from: noon)
        return (weekday - calendar.firstWeekday + weekdays) % weekdays
    }
}
