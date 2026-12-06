import ChronoCore
import GRDB

/// SQLite-backed `TargetOverrideStore`: one `targetOverride` row per local day.
public struct GRDBTargetOverrideStore: TargetOverrideStore {
    private let writer: any DatabaseWriter

    public init(database: AppDatabase) {
        self.writer = database.writer
    }

    public func overrides(in range: ClosedRange<DayKey>) async throws -> [DayKey: Duration] {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in try Self.fetch(db, in: range) }
        }
    }

    public func setOverride(_ target: Duration?, for day: DayKey) async throws {
        if let target { try TargetOverrideRules.validate(target) }
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                guard let target else {
                    try db.execute(sql: "DELETE FROM targetOverride WHERE day = ?", arguments: [day.description])
                    return
                }
                try db.execute(
                    sql: """
                        INSERT INTO targetOverride (day, targetSeconds) VALUES (?, ?)
                        ON CONFLICT(day) DO UPDATE SET targetSeconds = excluded.targetSeconds
                        """,
                    arguments: [day.description, target.wholeSeconds])
            }
        }
    }

    public func observeOverrides(in range: ClosedRange<DayKey>)
        -> AsyncThrowingStream<[DayKey: Duration], any Error>
    {
        ValueObservation.tracking { db in try Self.fetch(db, in: range) }
            .removeDuplicates()
            .stream(in: writer)
    }

    private static func fetch(_ db: Database, in range: ClosedRange<DayKey>) throws -> [DayKey: Duration] {
        try decode(
            Row.fetchAll(
                db, sql: "SELECT day, targetSeconds FROM targetOverride WHERE day BETWEEN ? AND ?",
                arguments: [range.lowerBound.description, range.upperBound.description]))
    }

    /// Every stored override.
    static func fetchAll(_ db: Database) throws -> [DayKey: Duration] {
        try decode(Row.fetchAll(db, sql: "SELECT day, targetSeconds FROM targetOverride"))
    }

    private static func decode(_ rows: [Row]) throws -> [DayKey: Duration] {
        return try rows.reduce(into: [:]) { result, row in
            if let day = DayKey(try row.decode(String.self, forColumn: "day")) {
                result[day] = .seconds(try row.decode(Int64.self, forColumn: "targetSeconds"))
            }
        }
    }
}
