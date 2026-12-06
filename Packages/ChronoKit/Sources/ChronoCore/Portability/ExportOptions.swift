import Foundation

/// The file formats of the portable export (spec data-portability D7).
public enum ExportFormat: String, CaseIterable, Sendable {
    case json, csv, markdown, sqlite

    public var fileExtension: String {
        switch self {
        case .json: "json"
        case .csv: "csv"
        case .markdown: "md"
        case .sqlite: "sqlite"
        }
    }
}

/// Which entries to export: those that **start** in the range (spec D7).
public enum ExportRange: Sendable, Equatable {
    case allTime, last30Days, thisQuarter
    case custom(from: DayKey, to: DayKey)

    /// The range as a time interval, or `nil` for all time. Whole days in `calendar`, today included.
    public func interval(today: DayKey, calendar: Calendar) -> DateInterval? {
        guard let days = dayRange(today: today) else { return nil }
        guard let start = Self.startOfDay(days.first, calendar),
            let end = days.last.adding(days: 1).flatMap({ Self.startOfDay($0, calendar) }), end > start
        else { return nil }
        return DateInterval(start: start, end: end)
    }

    /// The first and last day, both included.
    public func dayRange(today: DayKey) -> (first: DayKey, last: DayKey)? {
        switch self {
        case .allTime:
            return nil
        case .last30Days:
            return (today.adding(days: 1 - Self.recentDays) ?? today, today)
        case .thisQuarter:
            let firstMonth = (today.month - 1) / Self.monthsPerQuarter * Self.monthsPerQuarter + 1
            let nextYear = firstMonth + Self.monthsPerQuarter > Self.monthsPerYear
            let next = DayKey(
                year: today.year + (nextYear ? 1 : 0),
                month: nextYear ? 1 : firstMonth + Self.monthsPerQuarter, day: 1)
            return (DayKey(year: today.year, month: firstMonth, day: 1), next.adding(days: -1) ?? today)
        case .custom(let from, let to):
            return (min(from, to), max(from, to))
        }
    }

    private static let recentDays = 30
    private static let monthsPerQuarter = 3
    private static let monthsPerYear = 12

    private static func startOfDay(_ day: DayKey, _ calendar: Calendar) -> Date? {
        day.noon(in: calendar).map { calendar.startOfDay(for: $0) }
    }
}

/// Everything the export dialog chooses (spec D7).
public struct ExportOptions: Sendable, Equatable {
    public var format: ExportFormat
    public var range: ExportRange
    public var includeTags: Bool
    public var includeNotes: Bool
    public var includePauses: Bool
    /// The days marked as vacation, sick or time off in lieu (spec data-portability D7). CSV has no place for them.
    public var includeDaysOff: Bool

    public init(
        format: ExportFormat = .json, range: ExportRange = .allTime, includeTags: Bool = true,
        includeNotes: Bool = true, includePauses: Bool = true, includeDaysOff: Bool = true
    ) {
        self.format = format
        self.range = range
        self.includeTags = includeTags
        self.includeNotes = includeNotes
        self.includePauses = includePauses
        self.includeDaysOff = includeDaysOff
    }

    /// The suggested file name, `chrono-export-<yyyy-MM-dd>.<ext>`.
    public func fileName(today: DayKey) -> String { "chrono-export-\(today).\(format.fileExtension)" }
}
