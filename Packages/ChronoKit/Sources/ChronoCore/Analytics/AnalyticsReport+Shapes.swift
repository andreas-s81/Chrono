import Foundation

extension AnalyticsAggregates {
    /// The window of `peakWindow` length, sliding by `binMinutes`, with the most time; the earliest that begins on
    /// tracked time wins a tie (D5).
    func peak(of bins: [Duration]) -> AnalyticsReport.PeakWindow? {
        let total = bins.reduce(.zero, +)
        let width =
            AnalyticsLimits.peakWindow.components.seconds
            / Int64(AnalyticsLimits.binMinutes * ClockUnits.secondsPerMinute)
        let count = Int(width)
        guard total > .zero, bins.count >= count else { return nil }
        var best = (start: 0, sum: Duration.zero)
        for start in 0...(bins.count - count) {
            let sum = bins[start..<start + count].reduce(.zero, +)
            if sum > best.sum { best = (start, sum) }
        }
        // A window that begins before anything was tracked slides forward onto the first tracked step; it holds
        // the same time, since the step that comes in would otherwise have made it larger.
        while best.start + count < bins.count && bins[best.start] == .zero { best.start += 1 }
        let startMinute = best.start * AnalyticsLimits.binMinutes
        return .init(
            startMinute: startMinute, endMinute: startMinute + count * AnalyticsLimits.binMinutes,
            share: best.sum / total)
    }

    /// Rows by time, the first `donutRows` listed and the rest as "Other", with percentages that add up to 100 (D8).
    func categories(of totals: [AnalyticsCategory: Duration]) -> [AnalyticsReport.Category] {
        let total = totals.values.reduce(.zero, +)
        guard total > .zero else { return [] }
        func rank(_ category: AnalyticsCategory) -> Int {
            if case .tag(let id) = category { tagOrder.firstIndex(of: id) ?? Int.max - 1 } else { Int.max }
        }
        let sorted = totals.sorted { ($1.value, rank($0.key)) < ($0.value, rank($1.key)) }
        var rows: [(AnalyticsReport.Category.Kind, Duration)] = sorted.prefix(AnalyticsLimits.donutRows).map {
            (Self.kind($0.key), $0.value)
        }
        let rest = sorted.dropFirst(AnalyticsLimits.donutRows).reduce(Duration.zero) { $0 + $1.value }
        if rest > .zero { rows.append((.other, rest)) }
        let percents = Self.percentages(rows.map(\.1), of: total)
        return zip(rows, percents).map { .init(kind: $0.0, duration: $0.1, percent: $1) }
    }

    private static func kind(_ category: AnalyticsCategory) -> AnalyticsReport.Category.Kind {
        switch category {
        case .tag(let id): .tag(id)
        case .noTag: .noTag
        }
    }

    /// Whole percentages that add up to 100: the largest remainders get the leftover points.
    static func percentages(_ parts: [Duration], of total: Duration) -> [Int] {
        let exact = parts.map { $0 / total * 100 }
        var result = exact.map { Int($0.rounded(.down)) }
        let leftover = 100 - result.reduce(0, +)
        func remainder(_ index: Int) -> Double { exact[index] - exact[index].rounded(.down) }
        // Larger remainders first; equal ones in row order, so the result never depends on sort stability.
        let byRemainder = exact.indices.sorted { (remainder($1), $0) < (remainder($0), $1) }
        for index in byRemainder.prefix(max(0, leftover)) { result[index] += 1 }
        return result
    }

    /// The last `heatmapWeeks` weeks as columns of weekday cells (D10).
    func heatmap(perDay: [DayKey: Duration], calendar: Calendar) -> [[AnalyticsReport.HeatmapCell?]] {
        let today = period.today
        guard let noon = today.noon(in: calendar), let start = calendar.dateInterval(of: .weekOfYear, for: noon)?.start
        else { return [] }
        let thisWeek = DayKey(start, calendar: calendar)
        let days = Weekday.allCases.count
        return (0..<AnalyticsLimits.heatmapWeeks).map { week in
            let first = thisWeek.adding(days: -7 * (AnalyticsLimits.heatmapWeeks - 1 - week))
            return (0..<days).map { row in
                guard let day = first?.adding(days: row), day <= today else { return nil }
                let logged = perDay[day] ?? .zero
                return .init(day: day, logged: logged, level: Self.level(of: logged))
            }
        }
    }

    static func level(of logged: Duration) -> Int {
        guard logged > .zero else { return 0 }
        return (AnalyticsLimits.heatmapBounds.firstIndex { logged < $0 } ?? AnalyticsLimits.heatmapBounds.count) + 1
    }

    /// Working days back from today with at least half their target; a day off with time adds one, one without is
    /// skipped; today only counts, it never breaks the streak (D11).
    func streak(perDay: [DayKey: Duration], firstDay: DayKey?) -> AnalyticsReport.Streak {
        guard let firstDay else { return .init(days: 0, reachedLimit: false) }
        var count = 0
        for offset in 0..<AnalyticsLimits.streakLookbackDays {
            guard let day = period.today.adding(days: -offset), day >= firstDay else {
                return .init(days: count, reachedLimit: false)
            }
            let logged = perDay[day] ?? .zero
            let target = targets[day] ?? .zero
            let counts = target > .zero ? logged >= target * AnalyticsLimits.streakShare : logged > .zero
            if counts {
                count += 1
            } else if target > .zero && day != period.today {
                return .init(days: count, reachedLimit: false)
            }
        }
        return .init(days: count, reachedLimit: true)
    }
}
