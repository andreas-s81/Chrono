import ChronoCore
import GRDB

/// SQLite-backed `DayOffStore`: one `dayOff` row per marked local day (spec schedule D29).
public struct GRDBDayOffStore: DayOffStore {
    private let writer: any DatabaseWriter

    public init(database: AppDatabase) {
        self.writer = database.writer
    }

    public func daysOff(in range: ClosedRange<DayKey>) async throws -> [DayKey: DayOffKind] {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in try Self.fetch(db, in: range) }
        }
    }

    public func setDaysOff(_ kind: DayOffKind?, for days: [DayKey]) async throws {
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                for day in days {
                    guard let kind else {
                        try db.execute(sql: "DELETE FROM dayOff WHERE day = ?", arguments: [day.description])
                        continue
                    }
                    try db.execute(
                        sql: """
                            INSERT INTO dayOff (day, kind) VALUES (?, ?)
                            ON CONFLICT(day) DO UPDATE SET kind = excluded.kind
                            """,
                        arguments: [day.description, kind.rawValue])
                }
            }
        }
    }

    public func observeDaysOff(in range: ClosedRange<DayKey>)
        -> AsyncThrowingStream<[DayKey: DayOffKind], any Error>
    {
        ValueObservation.tracking { db in try Self.fetch(db, in: range) }
            .removeDuplicates()
            .stream(in: writer)
    }

    private static func fetch(_ db: Database, in range: ClosedRange<DayKey>) throws -> [DayKey: DayOffKind] {
        try decode(
            Row.fetchAll(
                db, sql: "SELECT day, kind FROM dayOff WHERE day BETWEEN ? AND ?",
                arguments: [range.lowerBound.description, range.upperBound.description]))
    }

    /// Every stored marker; a row that doesn't read back throws (the restore check relies on it).
    static func fetchAll(_ db: Database) throws -> [DayKey: DayOffKind] {
        try decode(Row.fetchAll(db, sql: "SELECT day, kind FROM dayOff"))
    }

    private static func decode(_ rows: [Row]) throws -> [DayKey: DayOffKind] {
        try rows.reduce(into: [:]) { result, row in
            guard let day = DayKey(try row.decode(String.self, forColumn: "day")),
                let kind = DayOffKind(rawValue: try row.decode(String.self, forColumn: "kind"))
            else { throw DayOffReadError() }
            result[day] = kind
        }
    }
}

/// A `dayOff` row that is not a day and a known kind.
struct DayOffReadError: Error, CustomStringConvertible {
    var description: String { "a day off row is not readable" }
}
