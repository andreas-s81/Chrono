import Foundation

/// What an export is built from: the entries and tags already chosen by range, and the moment it was made.
public struct ExportInput: Sendable {
    public var entries: [TimeEntry]
    public var tags: [Tag]
    /// The markers whose day lies in the range, by day (spec data-portability D7).
    public var daysOff: [DayOff]
    public var range: DateInterval?
    public var exportedAt: Date
    public var calendar: Calendar

    public init(
        entries: [TimeEntry], tags: [Tag], daysOff: [DayOff] = [], range: DateInterval?, exportedAt: Date,
        calendar: Calendar
    ) {
        self.entries = EntryRules.sorted(entries)
        self.tags = tags
        self.daysOff = daysOff.sorted { $0.day < $1.day }
        self.range = range
        self.exportedAt = exportedAt
        self.calendar = calendar
    }
}

/// The JSON, CSV and Markdown exports (spec data-portability D8–D10).
public enum ExportEncoder {
    /// The JSON's `format` marker. It is kept apart from analytics' `chrono-report`.
    public static let format = "chrono-export"
    public static let version = 1

    /// The text for a format. The SQLite copy is not text and is made by the backup store.
    public static func text(_ input: ExportInput, options: ExportOptions) -> String {
        switch options.format {
        case .json, .sqlite: json(input, options: options)
        case .csv: csv(input, options: options)
        case .markdown: markdown(input, options: options)
        }
    }

    /// Version 1: keys sorted, times ISO 8601 in UTC, durations in whole seconds.
    public static func json(_ input: ExportInput, options: ExportOptions) -> String {
        let document = JSONDocument(input, options: options)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        // The document holds only strings, numbers, dates and nulls, so encoding it cannot fail.
        return (try? String(decoding: encoder.encode(document), as: UTF8.self)) ?? "{}"
    }

    static func seconds(_ duration: Duration) -> Int { ReportEncoding.seconds(duration) }
}

private struct JSONDocument: Encodable {
    let format = ExportEncoder.format
    let version = ExportEncoder.version
    let exportedAt: Date
    let range: Range?
    let tags: [TagRecord]?
    let daysOff: [DayOffRecord]?
    let entries: [EntryRecord]

    struct DayOffRecord: Encodable {
        let day: String
        let kind: String

        init(_ dayOff: DayOff) {
            day = dayOff.day.description
            kind = dayOff.kind.rawValue
        }
    }

    struct Range: Encodable {
        let from: Date
        let to: Date
    }

    struct TagRecord: Encodable {
        let id: UUID
        let name: String
        let colorHex: String
        let sortOrder: Int
        let isArchived: Bool
        let shortCode: String?
        let summary: String?
        let kind: String?
        let weeklyTargetSeconds: Int?

        init(_ tag: Tag) {
            id = tag.id
            name = tag.name
            colorHex = tag.colorHex
            sortOrder = tag.sortOrder
            isArchived = tag.isArchived
            shortCode = tag.shortCode
            summary = tag.summary
            kind = tag.kind
            weeklyTargetSeconds = tag.weeklyTarget.map(ExportEncoder.seconds)
        }
    }

    struct PauseRecord: Encodable {
        let startedAt: Date
        let endedAt: Date
        let kind: String
    }

    struct EntryRecord: Encodable {
        let id: UUID
        let title: String
        let startedAt: Date
        let endedAt: Date
        let activeSeconds: Int
        let tags: [UUID]?
        let notes: String?
        let pauses: [PauseRecord]?

        init(_ entry: TimeEntry, options: ExportOptions) {
            id = entry.id
            title = entry.title
            startedAt = entry.startedAt
            endedAt = entry.endedAt
            activeSeconds = ExportEncoder.seconds(entry.activeDuration)
            tags = options.includeTags ? entry.tagIDs : nil
            notes = options.includeNotes ? entry.notes : nil
            pauses =
                options.includePauses
                ? entry.pauses.map { PauseRecord(startedAt: $0.startedAt, endedAt: $0.endedAt, kind: $0.kind.rawValue) }
                : nil
        }
    }

    init(_ input: ExportInput, options: ExportOptions) {
        exportedAt = input.exportedAt
        range = input.range.map { Range(from: $0.start, to: $0.end) }
        tags = options.includeTags ? input.tags.map(TagRecord.init) : nil
        daysOff = options.includeDaysOff ? input.daysOff.map(DayOffRecord.init) : nil
        entries = input.entries.map { EntryRecord($0, options: options) }
    }
}
