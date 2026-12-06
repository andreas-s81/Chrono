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
            try await writer.write { db in try Self.update(entry, at: now, db) }
        }
    }

    @discardableResult
    public func insertMakingRoom(_ entry: TimeEntry) async throws -> EntryTrimPlan {
        let entry = try EntryRules.validate(entry)
        let now = time.now
        return try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                guard try !TimeEntryRecord.exists(db, key: entry.id) else {
                    throw ChronoCore.PersistenceError.duplicateID(entry.id)
                }
                try Self.ensureKnownTags(entry.tagIDs, db)
                let plan = try Self.makeRoom(for: entry, at: now, db)
                try Self.insert(entry, at: now, db)
                return plan
            }
        }
    }

    @discardableResult
    public func updateMakingRoom(_ entry: TimeEntry) async throws -> EntryTrimPlan {
        let entry = try EntryRules.validate(entry)
        let now = time.now
        return try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                guard try TimeEntryRecord.exists(db, key: entry.id.databaseKey) else {
                    throw ChronoCore.PersistenceError.notFound
                }
                try Self.ensureKnownTags(entry.tagIDs, db)
                let plan = try Self.makeRoom(for: entry, at: now, db)
                try Self.update(entry, at: now, db)
                return plan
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

    public func totals(startingIn interval: DateInterval?) async throws -> EntryTotalsReport {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in try Self.fetchTotals(db, startingIn: interval) }
        }
    }

    public func observeTotals(startingIn interval: DateInterval?) -> AsyncThrowingStream<EntryTotalsReport, any Error> {
        ValueObservation
            .tracking { db in try Self.fetchTotals(db, startingIn: interval) }
            .removeDuplicates()
            .stream(in: writer)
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
        guard try !TimeEntryRecord.exists(db, key: entry.id) else {
            throw ChronoCore.PersistenceError.duplicateID(entry.id)
        }
        try ensureKnownTags(entry.tagIDs, db)
        try TimeEntryRecord(entry, createdAt: now, updatedAt: now).insert(db)
        try writeTags(of: entry, db)
        try EntryPauseStorage.write(entry.pauses, of: entry.id, db)
    }

    /// Replaces the stored `entry`, its tags and its pauses.
    private static func update(_ entry: TimeEntry, at now: Date, _ db: Database) throws {
        guard let existing = try TimeEntryRecord.fetchOne(db, key: entry.id.databaseKey) else {
            throw ChronoCore.PersistenceError.notFound
        }
        try ensureKnownTags(entry.tagIDs, db)
        try TimeEntryRecord(entry, createdAt: existing.createdAt, updatedAt: now).update(db)
        try writeTags(of: entry, db)
        try EntryPauseStorage.write(entry.pauses, of: entry.id, db)
    }

    /// Cuts back, splits or deletes the stored entries `entry` overlaps (`EntryTrimming`), in `db`'s transaction.
    @discardableResult
    static func makeRoom(for entry: TimeEntry, at now: Date, _ db: Database) throws -> EntryTrimPlan {
        let others = try fetchEntries(db, overlapping: DateInterval(start: entry.startedAt, end: entry.endedAt))
        let plan = EntryTrimming.plan(placing: entry, among: others)
        for id in plan.deletes { _ = try TimeEntryRecord.deleteOne(db, key: id.databaseKey) }
        for trimmed in plan.updates { try update(trimmed, at: now, db) }
        for later in plan.inserts { try insert(later, at: now, db) }
        return plan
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

    /// Both aggregates in one read, so the overall and per-tag totals always agree (spec tags D4: by start).
    private static func fetchTotals(_ db: Database, startingIn interval: DateInterval?) throws -> EntryTotalsReport {
        let filter = interval == nil ? "" : "WHERE e.startedAt >= ? AND e.startedAt < ?"
        let arguments: StatementArguments = interval.map { [$0.start, $0.end] } ?? []
        let overallRow = try Row.fetchOne(
            db, sql: "SELECT count(*) AS n, coalesce(sum(e.activeSeconds), 0) AS s FROM timeEntry e \(filter)",
            arguments: arguments)
        var byTag: [Tag.ID: EntryTotals] = [:]
        let rows = try Row.fetchCursor(
            db,
            sql: """
                SELECT t.tagId, count(*) AS n, coalesce(sum(e.activeSeconds), 0) AS s
                FROM timeEntryTag t JOIN timeEntry e ON e.id = t.entryId
                \(filter)
                GROUP BY t.tagId
                """,
            arguments: arguments)
        while let row = try rows.next() {
            byTag[try row.decode(UUID.self, forColumn: "tagId")] = try totals(of: row)
        }
        return EntryTotalsReport(overall: try overallRow.map(totals) ?? .none, byTag: byTag)
    }

    /// Reads a `(n, s)` aggregate row: an entry count and whole seconds (0 when there are no rows).
    private static func totals(of row: Row) throws -> EntryTotals {
        let seconds = try row.decode(Int64.self, forColumn: "s")
        return EntryTotals(entryCount: try row.decode(Int.self, forColumn: "n"), activeDuration: .seconds(seconds))
    }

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
            let entryID = try row.decode(UUID.self, forColumn: "entryId")
            let tagID = try row.decode(UUID.self, forColumn: "tagId")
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
