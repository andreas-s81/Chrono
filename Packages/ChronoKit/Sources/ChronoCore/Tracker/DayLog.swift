import Foundation

/// The part of the day a row starts in (spec tracker D10).
public enum DayBlock: Int, CaseIterable, Sendable {
    case morning, afternoon, evening

    public static func of(_ date: Date, calendar: Calendar) -> DayBlock {
        let hour = calendar.component(.hour, from: date)
        if hour < TrackerLimits.afternoonStartHour { return .morning }
        return hour < TrackerLimits.eveningStartHour ? .afternoon : .evening
    }
}

/// One line of today's log: a committed entry, or the current session.
public enum LogRow: Sendable, Equatable, Identifiable {
    public enum ID: Hashable, Sendable {
        case entry(TimeEntry.ID)
        case session
    }

    case entry(TimeEntry)
    case session(ActiveSession)

    public var id: ID {
        switch self {
        case .entry(let entry): .entry(entry.id)
        case .session: .session
        }
    }

    public var startedAt: Date {
        switch self {
        case .entry(let entry): entry.startedAt
        case .session(let session): session.firstStartedAt
        }
    }

    public var tagIDs: [Tag.ID] {
        switch self {
        case .entry(let entry): entry.tagIDs
        case .session(let session): session.tagIDs
        }
    }

    public func activeDuration(at now: Date) -> Duration {
        switch self {
        case .entry(let entry): entry.activeDuration
        case .session(let session): TimerRules.activeDuration(of: session, at: now)
        }
    }
}

/// One day block with its rows, latest first.
public struct LogSection: Sendable, Equatable, Identifiable {
    public let block: DayBlock
    public let rows: [LogRow]

    public var id: DayBlock { block }

    public func subtotal(at now: Date) -> Duration {
        rows.reduce(.zero) { $0 + $1.activeDuration(at: now) }
    }
}

/// Today's log (spec tracker D1, D10, D11): what starts today, in blocks, latest first.
public enum DayLog {
    /// Today's rows. Entries and a session that started on another day are left out.
    public static func rows(
        entries: [TimeEntry], session: ActiveSession?, at now: Date, calendar: Calendar
    ) -> [LogRow] {
        guard let day = calendar.dateInterval(of: .day, for: now) else { return [] }
        let today = entries.filter { EntryRules.startsIn($0, day) }.map(LogRow.entry)
        let current = session.flatMap { session -> LogRow? in
            let isToday = session.firstStartedAt >= day.start && session.firstStartedAt < day.end
            return isToday ? .session(session) : nil
        }
        // The current session leads its block even if a later manual entry exists.
        return (current.map { [$0] } ?? []) + today.sorted { $0.startedAt > $1.startedAt }
    }

    /// `rows` grouped into blocks, latest block first; with `filter`, only rows with that tag.
    public static func sections(of rows: [LogRow], filter: Tag.ID?, calendar: Calendar) -> [LogSection] {
        let shown = filter.map { tag in rows.filter { $0.tagIDs.contains(tag) } } ?? rows
        let blocks = Dictionary(grouping: shown) { DayBlock.of($0.startedAt, calendar: calendar) }
        return DayBlock.allCases.reversed().compactMap { block in
            blocks[block].map { LogSection(block: block, rows: $0) }
        }
    }
}
