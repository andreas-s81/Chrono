import ChronoCore
import Foundation
import GRDB

/// SQLite-backed `ActiveSessionStore`: one row with `id = 1`, plus its ordered tags.
public struct GRDBActiveSessionStore: ActiveSessionStore {
    private let writer: any DatabaseWriter
    private let time: any TimeSource

    public init(database: AppDatabase, time: any TimeSource) {
        self.writer = database.writer
        self.time = time
    }

    public func load() async throws -> ActiveSession? {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in try Self.fetchSession(db) }
        }
    }

    public func save(_ session: ActiveSession) async throws {
        let session = try ActiveSessionRules.validate(session)
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in try Self.write(session, db) }
        }
    }

    public func discard() async throws {
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in try Self.deleteSession(db) }
        }
    }

    public func commit(_ entry: TimeEntry) async throws {
        let entry = try EntryRules.validate(entry)
        let now = time.now
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                guard try ActiveSessionRecord.exists(db, key: ActiveSessionRecord.singletonID) else {
                    throw ChronoCore.PersistenceError.notFound
                }
                try GRDBEntryStore.makeRoom(for: entry, at: now, db)
                try GRDBEntryStore.insert(entry, at: now, db)
                try Self.deleteSession(db)
            }
        }
    }

    public func commit(_ entry: TimeEntry, thenStart next: ActiveSession) async throws {
        let entry = try EntryRules.validate(entry)
        let next = try ActiveSessionRules.validate(next)
        let now = time.now
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                guard try ActiveSessionRecord.exists(db, key: ActiveSessionRecord.singletonID) else {
                    throw ChronoCore.PersistenceError.notFound
                }
                try GRDBEntryStore.makeRoom(for: entry, at: now, db)
                try GRDBEntryStore.insert(entry, at: now, db)
                try Self.write(next, db)
            }
        }
    }

    public func observe() -> AsyncThrowingStream<ActiveSession?, any Error> {
        ValueObservation
            .tracking { db in try Self.fetchSession(db) }
            .removeDuplicates()
            .stream(in: writer)
    }

    static func fetchSession(_ db: Database) throws -> ActiveSession? {
        guard let record = try ActiveSessionRecord.fetchOne(db, key: ActiveSessionRecord.singletonID) else {
            return nil
        }
        let tagIDs = try String.fetchAll(db, sql: "SELECT tagId FROM activeSessionTag ORDER BY position")
        let pauses = try ActiveSessionPauseRecord.fetchAll(
            db, sql: "SELECT * FROM activeSessionPause ORDER BY startedAt")
        return record.session(tagIDs: tagIDs.compactMap(UUID.init(uuidString:)), pauses: pauses.map(\.pause))
    }

    /// Replaces the single session row, its tags and its pauses.
    private static func write(_ session: ActiveSession, _ db: Database) throws {
        try GRDBEntryStore.ensureKnownTags(session.tagIDs, db)
        try ActiveSessionRecord(session).save(db)
        try db.execute(sql: "DELETE FROM activeSessionTag")
        for (position, tagID) in session.tagIDs.enumerated() {
            try ActiveSessionTagRecord(tagId: tagID, position: position).insert(db)
        }
        try db.execute(sql: "DELETE FROM activeSessionPause")
        for pause in session.pauses {
            try ActiveSessionPauseRecord(pause).insert(db)
        }
    }

    private static func deleteSession(_ db: Database) throws {
        try db.execute(sql: "DELETE FROM activeSessionTag")
        try db.execute(sql: "DELETE FROM activeSessionPause")
        try db.execute(sql: "DELETE FROM activeSession")
    }
}

/// The `activeSession` singleton row.
struct ActiveSessionRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "activeSession"
    static let singletonID: Int64 = 1

    var id: Int64 = singletonID
    var title: String
    var firstStartedAt: Date
    var pausedSince: Date?
    var notes: String?

    init(_ session: ActiveSession) {
        title = session.title
        firstStartedAt = session.firstStartedAt
        pausedSince = session.pausedSince
        notes = session.notes
    }

    func session(tagIDs: [Tag.ID], pauses: [Pause]) -> ActiveSession {
        ActiveSession(
            title: title, firstStartedAt: firstStartedAt, pauses: pauses, pausedSince: pausedSince, notes: notes,
            tagIDs: tagIDs)
    }
}

/// Row in `activeSessionTag`; `position` keeps the session's tag order.
struct ActiveSessionTagRecord: Codable, PersistableRecord {
    static let databaseTableName = "activeSessionTag"
    static func databaseUUIDEncodingStrategy(for column: String) -> DatabaseUUIDEncodingStrategy { .chronoText }

    var tagId: UUID
    var position: Int
}

/// Row in `activeSessionPause`: a finished pause of the single session.
struct ActiveSessionPauseRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "activeSessionPause"
    static func databaseUUIDEncodingStrategy(for column: String) -> DatabaseUUIDEncodingStrategy { .chronoText }

    var id: UUID
    var sessionId: Int64 = ActiveSessionRecord.singletonID
    var startedAt: Date
    var endedAt: Date
    var kind: PauseKind

    init(_ pause: Pause) {
        id = pause.id
        startedAt = pause.startedAt
        endedAt = pause.endedAt
        kind = pause.kind
    }

    var pause: Pause {
        Pause(id: id, startedAt: startedAt, endedAt: endedAt, kind: kind)
    }
}
