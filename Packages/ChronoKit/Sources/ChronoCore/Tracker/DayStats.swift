import Foundation

/// The three tiles (spec tracker D1–D4).
public struct DayStats: Sendable, Equatable {
    /// The same figure as the sidebar footer (`LoggedTime`).
    public var logged: Duration
    /// Today minus yesterday by the same time of day; `nil` when yesterday had nothing by then (D2).
    public var paceDelta: Duration?
    /// Committed entries that started today (D3).
    public var sessionCount: Int
    public var averageSession: Duration?
    public var target: Duration

    public init(
        logged: Duration = .zero, paceDelta: Duration? = nil, sessionCount: Int = 0,
        averageSession: Duration? = nil, target: Duration = .zero
    ) {
        self.logged = logged
        self.paceDelta = paceDelta
        self.sessionCount = sessionCount
        self.averageSession = averageSession
        self.target = target
    }

    /// Logged over target; `nil` on a day without one.
    public var progress: Double? {
        target > .zero ? logged / target : nil
    }

    /// Time still missing; negative once the target is passed.
    public var remaining: Duration { target - logged }

    /// How many session dashes to draw and how many are filled (D3).
    public var dashes: (filled: Int, total: Int) {
        let total = min(max(sessionCount, TrackerLimits.minimumDashes), TrackerLimits.maximumDashes)
        return (min(sessionCount, total), total)
    }

    /// `entries` must hold at least those that start today or yesterday.
    public static func make(
        entries: [TimeEntry], session: ActiveSession?, target: Duration, at now: Date, calendar: Calendar
    ) -> DayStats {
        let logged = LoggedTime.today(entries: entries, session: session, at: now, calendar: calendar)
        var stats = DayStats(logged: logged, target: target)
        guard let today = calendar.dateInterval(of: .day, for: now) else { return stats }
        let committed = entries.filter { EntryRules.startsIn($0, today) }
        stats.sessionCount = committed.count
        if !committed.isEmpty {
            stats.averageSession = committed.reduce(.zero) { $0 + $1.activeDuration } / committed.count
        }
        let byThen = yesterday(entries: entries, at: now, calendar: calendar)
        stats.paceDelta = byThen > .zero ? logged - byThen : nil
        return stats
    }

    /// What yesterday's entries had counted by this time of day.
    private static func yesterday(entries: [TimeEntry], at now: Date, calendar: Calendar) -> Duration {
        // The same wall-clock time, also across a daylight-saving change.
        guard let cutoff = calendar.date(byAdding: .day, value: -1, to: now),
            let day = calendar.dateInterval(of: .day, for: cutoff)
        else { return .zero }
        return entries.filter { EntryRules.startsIn($0, day) }.reduce(.zero) {
            $0 + TimerRules.activeDuration(of: $1, upTo: cutoff)
        }
    }
}
