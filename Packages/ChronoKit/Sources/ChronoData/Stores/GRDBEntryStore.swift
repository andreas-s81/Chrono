import ChronoCore
import Foundation
import GRDB

/// SQLite-backed `EntryStore`.
public struct GRDBEntryStore: EntryStore {
    private let writer: any DatabaseWriter
    private let time: any TimeSource

    public init(database: AppDatabase, time: any TimeSource) {
        self.writer = database.writer
        self.time = time
    }

    public func entries(overlapping interval: DateInterval) async throws -> [TimeEntry] {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in try Self.fetchEntries(db, overlapping: interval) }
        }
    }

    public func entry(id: TimeEntry.ID) async throws -> TimeEntry? {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in
                guard let record = try TimeEntryRecord.fetchOne(db, key: id.databaseKey) else { return nil }
                return record.entry(
                    tagIDs: try Self.fetchTagIDs(db, entryIDs: [id])[id] ?? [],
                    pauses: try EntryPauseStorage.fetch(db, entryIDs: [id])[id] ?? [])
            }
        }
    }

    public func insert(_ entry: TimeEntry) async throws {
        let entry = try EntryRules.validate(entry)
        let now = time.now
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in try Self.insert(entry, at: now, db) }
        }
    }

    public func update(_ entry: TimeEntry) async throws {
        let entry = try EntryRules.validate(entry)
        let now = time.now
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                guard let existing = try TimeEntryRecord.fetchOne(db, key: entry.id.databaseKey) else {
                    throw ChronoCore.PersistenceError.notFound
                }
                try Self.ensureKnownTags(entry.tagIDs, db)
                try TimeEntryRecord(entry, createdAt: existing.createdAt, updatedAt: now).update(db)
                try Self.writeTags(of: entry, db)
                try EntryPauseStorage.write(entry.pauses, of: entry.id, db)
            }
        }
    }

    public func delete(id: TimeEntry.ID) async throws {
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                guard try TimeEntryRecord.deleteOne(db, key: id.databaseKey) else {
                    throw ChronoCore.PersistenceError.notFound
                }
            }
        }
    }

    public func totalActiveDuration(byTagIn interval: DateInterval?) async throws -> [Tag.ID: Duration] {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in
                var sql = """
                    SELECT t.tagId, SUM(e.activeSeconds) AS total
                    FROM timeEntryTag t JOIN timeEntry e ON e.id = t.entryId
                    """
                var arguments: StatementArguments = []
                if let interval {
                    sql += " WHERE e.startedAt < ? AND e.endedAt > ?"
                    arguments = [interval.end, interval.start]
                }
                sql += " GROUP BY t.tagId"
                var totals: [Tag.ID: Duration] = [:]
                let rows = try Row.fetchCursor(db, sql: sql, arguments: arguments)
                while let row = try rows.next() {
                    let tagID: UUID = row["tagId"]
                    let seconds: Int64 = row["total"]
                    totals[tagID] = .seconds(seconds)
                }
                return totals
            }
        }
    }

    public func observeEntries(overlapping interval: DateInterval) -> AsyncThrowingStream<[TimeEntry], any Error> {
        ValueObservation
            .tracking { db in try Self.fetchEntries(db, overlapping: interval) }
            .removeDuplicates()
            .stream(in: writer)
    }

    // MARK: - Shared with other GRDB stores

    /// Inserts `entry`, its tags and its pauses. Used by `GRDBActiveSessionStore.commit` inside its own transaction.
    static func insert(_ entry: TimeEntry, at now: Date, _ db: Database) throws {
        try ensureKnownTags(entry.tagIDs, db)
        try TimeEntryRecord(entry, createdAt: now, updatedAt: now).insert(db)
        try writeTags(of: entry, db)
        try EntryPauseStorage.write(entry.pauses, of: entry.id, db)
    }

    static func fetchEntries(_ db: Database, overlapping interval: DateInterval) throws -> [TimeEntry] {
        let records = try TimeEntryRecord.fetchAll(
            db,
            sql: """
                SELECT * FROM timeEntry
                WHERE startedAt < ? AND endedAt > ?
                ORDER BY startedAt, id
                """,
            arguments: [interval.end, interval.start])
        let tags = try fetchTagIDs(
            db,
            sql: """
                SELECT t.entryId, t.tagId FROM timeEntryTag t
                JOIN timeEntry e ON e.id = t.entryId
                WHERE e.startedAt < ? AND e.endedAt > ?
                ORDER BY t.entryId, t.position
                """,
            arguments: [interval.end, interval.start])
        let pauses = try EntryPauseStorage.fetch(db, overlapping: interval)
        return records.map { $0.entry(tagIDs: tags[$0.id] ?? [], pauses: pauses[$0.id] ?? []) }
    }

    // MARK: - Private

    private static func fetchTagIDs(_ db: Database, entryIDs: [TimeEntry.ID]) throws -> [TimeEntry.ID: [Tag.ID]] {
        let placeholders = Array(repeating: "?", count: entryIDs.count).joined(separator: ", ")
        return try fetchTagIDs(
            db,
            sql:
                "SELECT entryId, tagId FROM timeEntryTag WHERE entryId IN (\(placeholders)) ORDER BY entryId, position",
            arguments: StatementArguments(entryIDs.map(\.databaseKey)))
    }

    private static func fetchTagIDs(
        _ db: Database, sql: String, arguments: StatementArguments
    ) throws -> [TimeEntry.ID: [Tag.ID]] {
        var result: [TimeEntry.ID: [Tag.ID]] = [:]
        let rows = try Row.fetchCursor(db, sql: sql, arguments: arguments)
        while let row = try rows.next() {
            let entryID: UUID = row["entryId"]
            let tagID: UUID = row["tagId"]
            result[entryID, default: []].append(tagID)
        }
        return result
    }

    static func ensureKnownTags(_ tagIDs: [Tag.ID], _ db: Database) throws {
        guard !tagIDs.isEmpty else { return }
        let placeholders = Array(repeating: "?", count: tagIDs.count).joined(separator: ", ")
        let known = try String.fetchSet(
            db, sql: "SELECT id FROM tag WHERE id IN (\(placeholders))",
            arguments: StatementArguments(tagIDs.map(\.databaseKey)))
        try EntryRules.ensureKnown(tagIDs, known: Set(known.compactMap(UUID.init(uuidString:))))
    }

    private static func writeTags(of entry: TimeEntry, _ db: Database) throws {
        try db.execute(sql: "DELETE FROM timeEntryTag WHERE entryId = ?", arguments: [entry.id.databaseKey])
        for (position, tagID) in entry.tagIDs.enumerated() {
            try TimeEntryTagRecord(entryId: entry.id, tagId: tagID, position: position).insert(db)
        }
    }
}

/// Row in the `timeEntry` table. Internal: only `ChronoCore.TimeEntry` crosses the module boundary.
struct TimeEntryRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "timeEntry"
    static func databaseUUIDEncodingStrategy(for column: String) -> DatabaseUUIDEncodingStrategy { .chronoText }

    var id: UUID
    var title: String
    var startedAt: Date
    var endedAt: Date
    var activeSeconds: Int64
    var notes: String?
    var createdAt: Date
    var updatedAt: Date

    init(_ entry: TimeEntry, createdAt: Date, updatedAt: Date) {
        id = entry.id
        title = entry.title
        startedAt = entry.startedAt
        endedAt = entry.endedAt
        activeSeconds = entry.activeDuration.components.seconds
        notes = entry.notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    func entry(tagIDs: [Tag.ID], pauses: [Pause]) -> TimeEntry {
        TimeEntry(
            id: id, title: title, startedAt: startedAt, endedAt: endedAt,
            activeDuration: .seconds(activeSeconds), notes: notes, tagIDs: tagIDs, pauses: pauses)
    }
}

/// Row in the `timeEntryTag` table; `position` keeps the entry's tag order.
struct TimeEntryTagRecord: Codable, PersistableRecord {
    static let databaseTableName = "timeEntryTag"
    static func databaseUUIDEncodingStrategy(for column: String) -> DatabaseUUIDEncodingStrategy { .chronoText }

    var entryId: UUID
    var tagId: UUID
    var position: Int
}
