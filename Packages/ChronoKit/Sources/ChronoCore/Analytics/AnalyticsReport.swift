import Foundation

/// The figures of the analytics screen at one moment (spec analytics D3–D11).
public struct AnalyticsReport: Sendable, Equatable {
    public struct DayFigure: Sendable, Equatable {
        public let day: DayKey
        public let logged: Duration
        public let target: Duration

        public var reachedTarget: Bool { target > .zero && logged >= target }
    }

    /// The window of the day with the most tracked time (D5), in minutes into the day.
    public struct PeakWindow: Sendable, Equatable {
        public enum Daypart: Sendable { case morning, afternoon, evening }

        public let startMinute: Int
        public let endMinute: Int
        /// Of all the time tracked in the range.
        public let share: Double

        public var daypart: Daypart {
            if startMinute < AnalyticsLimits.afternoonStart {
                .morning
            } else if startMinute < AnalyticsLimits.eveningStart {
                .afternoon
            } else {
                .evening
            }
        }
    }

    public enum ConsistencyWord: Sendable { case consistent, building, irregular }

    public struct Category: Sendable, Equatable, Identifiable {
        public enum Kind: Hashable, Sendable {
            case tag(Tag.ID)
            case noTag
            case other
        }

        public let kind: Kind
        public let duration: Duration
        /// Whole percent; the rows add up to 100.
        public let percent: Int

        public var id: Kind { kind }
    }

    public struct HeatmapCell: Sendable, Equatable {
        public let day: DayKey
        public let logged: Duration
        /// 0 for nothing, up to `AnalyticsLimits.heatmapBounds.count` (D10).
        public let level: Int
    }

    public struct Streak: Sendable, Equatable {
        public let days: Int
        /// The count reached the lookback's end and may be longer (D11).
        public let reachedLimit: Bool

        public init(days: Int, reachedLimit: Bool) {
            self.days = days
            self.reachedLimit = reachedLimit
        }
    }

    public struct Compliance: Sendable, Equatable {
        public let met: Int
        public let of: Int

        public init(met: Int, of: Int) {
            self.met = met
            self.of = of
        }
    }

    public let period: AnalyticsPeriod
    public let total: Duration
    /// Against the previous period up to the same moment, as a fraction (0.142 is +14.2%); `nil` without data (D3).
    public let change: Double?
    public let days: [DayFigure]
    public let average: Duration?
    public let goal: Duration?
    public let peak: PeakWindow?
    public let consistency: Int?
    public let compliance: Compliance?
    public let categories: [Category]
    /// Weeks oldest first; each holds one cell per weekday row, `nil` after today (D10).
    public let heatmap: [[HeatmapCell?]]
    public let streak: Streak

    public var consistencyWord: ConsistencyWord? {
        consistency.map {
            if $0 >= AnalyticsLimits.consistentFrom {
                .consistent
            } else if $0 >= AnalyticsLimits.buildingFrom {
                .building
            } else {
                .irregular
            }
        }
    }

    /// Nothing is tracked in the range (D14).
    public var isEmpty: Bool { total == .zero }
}

extension AnalyticsAggregates {
    /// Every figure at `now`, with the running session counted as if it were stopped then.
    public func report(session: ActiveSession?, at now: Date, calendar: Calendar) -> AnalyticsReport {
        var tally = tally
        if let session {
            tally.add(
                TimeEntry.snapshot(of: session, at: now), period: period, tagOrder: tagOrder, calendar: calendar)
        }
        let figures = period.days.map { day in
            AnalyticsReport.DayFigure(
                day: day, logged: tally.perDay[day] ?? .zero, target: targets[day] ?? .zero)
        }
        let total = figures.reduce(Duration.zero) { $0 + $1.logged }
        let counted = counted(figures, firstDay: tally.firstDay)
        let measured = counted.filter { $0.day != period.today || $0.reachedTarget }
        return AnalyticsReport(
            period: period, total: total, change: change(total: total, at: now, calendar: calendar),
            days: figures, average: Self.mean(counted.map(\.logged)), goal: Self.mean(counted.map(\.target)),
            peak: peak(of: tally.bins), consistency: consistency(of: measured),
            compliance: measured.isEmpty
                ? nil : .init(met: measured.filter(\.reachedTarget).count, of: measured.count),
            categories: categories(of: tally.categories),
            heatmap: heatmap(perDay: tally.perDay, calendar: calendar),
            streak: streak(perDay: tally.perDay, firstDay: tally.firstDay))
    }

    /// The days with a target that have begun, from the first day with an entry on (D0, D4).
    private func counted(_ figures: [AnalyticsReport.DayFigure], firstDay: DayKey?) -> [AnalyticsReport.DayFigure] {
        guard let firstDay else { return [] }
        return figures.filter { $0.day >= firstDay && $0.target > .zero }
    }

    private static func mean(_ values: [Duration]) -> Duration? {
        values.isEmpty ? nil : values.reduce(.zero, +) / values.count
    }

    private func consistency(of days: [AnalyticsReport.DayFigure]) -> Int? {
        guard !days.isEmpty else { return nil }
        let fulfilment = days.reduce(0.0) { $0 + min($1.logged / $1.target, 1) }
        return Int((fulfilment / Double(days.count) * 100).rounded())
    }

    /// Against the previous period's whole days and its last day cut at the same moment (D3).
    private func change(total: Duration, at now: Date, calendar: Calendar) -> Double? {
        guard let moment = period.sameMoment(as: now, calendar: calendar) else { return nil }
        let cut = previousLastDay.reduce(Duration.zero) {
            $0 + TimerRules.activeDuration(of: $1, upTo: moment)
        }
        let previous = previousWholeTotal + cut
        return previous > .zero ? total / previous - 1 : nil
    }
}
