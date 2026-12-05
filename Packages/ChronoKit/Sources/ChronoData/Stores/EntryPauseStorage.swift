import ChronoCore
import Foundation
import GRDB

/// Reads and writes the `timeEntryPause` rows of entries (spec timer-core, D10). Pauses are replaced as a whole
/// inside the caller's transaction, and fetched with one query per fetch, never one per entry.
enum EntryPauseStorage {
    /// Replaces the stored pauses of `entryID` with `pauses`.
    static func write(_ pauses: [Pause], of entryID: TimeEntry.ID, _ db: Database) throws {
        try db.execute(sql: "DELETE FROM timeEntryPause WHERE entryId = ?", arguments: [entryID.databaseKey])
        for pause in pauses {
            try TimeEntryPauseRecord(pause, entryId: entryID).insert(db)
        }
    }

    /// The pauses of the given entries, each list sorted by start.
    static func fetch(_ db: Database, entryIDs: [TimeEntry.ID]) throws -> [TimeEntry.ID: [Pause]] {
        let placeholders = Array(repeating: "?", count: entryIDs.count).joined(separator: ", ")
        return try fetch(
            db,
            sql: "SELECT * FROM timeEntryPause WHERE entryId IN (\(placeholders)) ORDER BY entryId, startedAt",
            arguments: StatementArguments(entryIDs.map(\.databaseKey)))
    }

    /// The pauses of every entry overlapping `interval` (the same filter as the entry query).
    static func fetch(_ db: Database, overlapping interval: DateInterval) throws -> [TimeEntry.ID: [Pause]] {
        try fetch(
            db,
            sql: """
                SELECT p.* FROM timeEntryPause p
                JOIN timeEntry e ON e.id = p.entryId
                WHERE e.startedAt < ? AND e.endedAt > ?
                ORDER BY p.entryId, p.startedAt
                """,
            arguments: [interval.end, interval.start])
    }

    private static func fetch(
        _ db: Database, sql: String, arguments: StatementArguments
    ) throws -> [TimeEntry.ID: [Pause]] {
        var result: [TimeEntry.ID: [Pause]] = [:]
        let records = try TimeEntryPauseRecord.fetchCursor(db, sql: sql, arguments: arguments)
        while let record = try records.next() {
            result[record.entryId, default: []].append(record.pause)
        }
        return result
    }
}

/// Row in the `timeEntryPause` table. Internal: only `ChronoCore.Pause` crosses the module boundary.
struct TimeEntryPauseRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "timeEntryPause"
    static func databaseUUIDEncodingStrategy(for column: String) -> DatabaseUUIDEncodingStrategy { .chronoText }

    var id: UUID
    var entryId: UUID
    var startedAt: Date
    var endedAt: Date
    var kind: PauseKind

    init(_ pause: Pause, entryId: UUID) {
        id = pause.id
        self.entryId = entryId
        startedAt = pause.startedAt
        endedAt = pause.endedAt
        kind = pause.kind
    }

    var pause: Pause {
        Pause(id: id, startedAt: startedAt, endedAt: endedAt, kind: kind)
    }
}
