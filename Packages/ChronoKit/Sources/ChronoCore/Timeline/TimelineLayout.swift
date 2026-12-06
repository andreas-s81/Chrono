import Foundation

/// One entry or the running session as drawn in one day column.
public struct TimelineBlock: Sendable, Equatable, Identifiable {
    public let row: LogRow
    /// Wall-clock hours into the day, 0 to 24.
    public let startHour: Double
    public let endHour: Double
    /// The pauses, in the same hours.
    public let gaps: [ClosedRange<Double>]
    public let continuesBefore: Bool
    public let continuesAfter: Bool
    /// The side-by-side position among blocks that run at the same time (D7).
    public internal(set) var lane = 0
    public internal(set) var laneCount = 1

    public var id: LogRow.ID { row.id }
}

/// Places rows into day columns (spec timeline D1, D3, D6, D7).
public enum TimelineLayout {
    public static let hoursPerDay = 24.0
    private static let minutesPerHour = Double(ClockUnits.minutesPerHour)
    private static let secondsPerHour = Duration.hours(1) / .seconds(1)

    /// The blocks of `day`, by start time. A row that crosses midnight is cut there.
    public static func blocks(of rows: [LogRow], on day: DayKey, at now: Date, calendar: Calendar)
        -> [TimelineBlock]
    {
        guard let bounds = TimelineSpan.interval(of: [day], calendar: calendar) else { return [] }
        let shown = rows.filter { row in
            if row.startedAt >= bounds.start { return row.startedAt < bounds.end }
            return row.endedAt(at: now) > bounds.start
        }
        let ordered = shown.sorted {
            ($0.startedAt, $1.endedAt(at: now)) < ($1.startedAt, $0.endedAt(at: now))
        }
        let blocks = ordered.map { block(of: $0, in: bounds, at: now, calendar: calendar) }
        return laned(blocks)
    }

    /// The other rows whose time intersects that of `id`; touching doesn't count (D7).
    public static func overlapping(_ id: LogRow.ID, in rows: [LogRow], at now: Date) -> [LogRow] {
        guard let target = rows.first(where: { $0.id == id }) else { return [] }
        return rows.filter {
            $0.id != id && $0.startedAt < target.endedAt(at: now) && target.startedAt < $0.endedAt(at: now)
        }
    }

    /// The wall-clock time of `date` in hours into `day`, 0 to 24: where it sits on the grid.
    public static func wallClockHour(of date: Date, in day: DateInterval, calendar: Calendar) -> Double {
        guard date < day.end else { return hoursPerDay }
        guard date > day.start else { return 0 }
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        return Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / minutesPerHour
            + Double(parts.second ?? 0) / secondsPerHour
    }

    private static func block(of row: LogRow, in day: DateInterval, at now: Date, calendar: Calendar)
        -> TimelineBlock
    {
        func hour(_ date: Date) -> Double {
            wallClockHour(of: date, in: day, calendar: calendar)
        }
        let start = max(row.startedAt, day.start)
        let end = max(start, min(row.endedAt(at: now), day.end))
        let gaps: [ClosedRange<Double>] = row.pauses.compactMap { pause in
            let from = max(pause.startedAt, start)
            let to = min(pause.endedAt, end)
            return to > from ? hour(from)...max(hour(from), hour(to)) : nil
        }
        return TimelineBlock(
            row: row, startHour: hour(start), endHour: max(hour(start), hour(end)), gaps: gaps,
            continuesBefore: row.startedAt < day.start, continuesAfter: row.endedAt(at: now) > day.end)
    }

    /// Gives each cluster of overlapping blocks its lanes: the first free one, as many as run at once.
    private static func laned(_ blocks: [TimelineBlock]) -> [TimelineBlock] {
        var result = blocks
        var cluster: [Int] = []
        var laneEnds: [Double] = []
        func close() {
            for index in cluster { result[index].laneCount = laneEnds.count }
            cluster = []
            laneEnds = []
        }
        for index in result.indices {
            let block = result[index]
            if let latest = laneEnds.max(), block.startHour >= latest { close() }
            if let free = laneEnds.firstIndex(where: { $0 <= block.startHour }) {
                result[index].lane = free
                laneEnds[free] = block.endHour
            } else {
                result[index].lane = laneEnds.count
                laneEnds.append(block.endHour)
            }
            cluster.append(index)
        }
        close()
        return result
    }
}

extension LogRow {
    /// Where the row's span ends: a running session reaches `now`, a paused one stops where it was paused.
    public func endedAt(at now: Date) -> Date {
        switch self {
        case .entry(let entry): entry.endedAt
        case .session(let session): TimerRules.end(of: session, at: now)
        }
    }

    public var pauses: [Pause] {
        switch self {
        case .entry(let entry): entry.pauses
        case .session(let session): session.pauses
        }
    }

    public var title: String {
        switch self {
        case .entry(let entry): entry.title
        case .session(let session): session.title
        }
    }

    public var notes: String? {
        switch self {
        case .entry(let entry): entry.notes
        case .session(let session): session.notes
        }
    }
}
