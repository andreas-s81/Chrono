import ChronoCore
import Foundation
import GRDB

/// SQLite-backed `TagStore`.
public struct GRDBTagStore: TagStore {
    private let writer: any DatabaseWriter
    private let time: any TimeSource

    public init(database: AppDatabase, time: any TimeSource) {
        self.writer = database.writer
        self.time = time
    }

    public func tags(includeArchived: Bool) async throws -> [Tag] {
        try await translatingErrors(path: writer.path) {
            try await writer.read { db in try Self.fetchTags(db, includeArchived: includeArchived) }
        }
    }

    public func insert(_ tag: Tag) async throws {
        let tag = try Self.validate(tag)
        let now = time.now
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                guard try !TagRecord.exists(db, key: tag.id) else {
                    throw ChronoCore.PersistenceError.duplicateID(tag.id)
                }
                try Self.ensureUnique(tag, db)
                try TagRecord(tag, createdAt: now).insert(db)
            }
        }
    }

    public func update(_ tag: Tag) async throws {
        let tag = try Self.validate(tag)
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                guard var record = try TagRecord.fetchOne(db, key: tag.id.databaseKey) else {
                    throw ChronoCore.PersistenceError.notFound
                }
                try Self.ensureUnique(tag, db)
                record.apply(tag)
                try record.update(db)
            }
        }
    }

    public func delete(id: Tag.ID) async throws {
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                guard try TagRecord.deleteOne(db, key: id.databaseKey) else {
                    throw ChronoCore.PersistenceError.notFound
                }
            }
        }
    }

    public func reorder(_ ids: [Tag.ID]) async throws {
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                let current = try Self.fetchTags(db, includeArchived: true)
                for tag in try TagRules.reordered(current, listing: ids) {
                    try db.execute(
                        sql: "UPDATE tag SET sortOrder = ? WHERE id = ?",
                        arguments: [tag.sortOrder, tag.id.databaseKey])
                }
            }
        }
    }

    public func observeTags(includeArchived: Bool) -> AsyncThrowingStream<[Tag], any Error> {
        ValueObservation
            .tracking { db in try Self.fetchTags(db, includeArchived: includeArchived) }
            .removeDuplicates()
            .stream(in: writer)
    }

    static func fetchTags(_ db: Database, includeArchived: Bool) throws -> [Tag] {
        let request = includeArchived ? TagRecord.all() : TagRecord.filter(Column("isArchived") == false)
        return TagRules.sorted(try request.fetchAll(db).map(\.tag))
    }

    private static func validate(_ tag: Tag) throws(ChronoCore.PersistenceError) -> Tag {
        do { return try tag.validated() } catch { throw .invalidTag(error) }
    }

    /// Unicode-aware uniqueness, checked inside the write transaction. SQLite's `COLLATE NOCASE` only folds
    /// ASCII, so it would let `Büro` and `büro` coexist. Short codes are ASCII; the unique index backs this up.
    private static func ensureUnique(_ tag: Tag, _ db: Database) throws {
        let others = try Row.fetchAll(
            db, sql: "SELECT id, name, shortCode FROM tag WHERE id != ?", arguments: [tag.id.databaseKey])
        if try others.contains(where: { TagRules.namesCollide(try $0.decode(String.self, forColumn: "name"), tag.name) }
        ) {
            throw ChronoCore.PersistenceError.duplicateTagName(tag.name)
        }
        if let code = tag.shortCode,
            try others.contains(where: {
                TagRules.shortCodesCollide(try $0.decode(String?.self, forColumn: "shortCode"), code)
            })
        {
            throw ChronoCore.PersistenceError.duplicateShortCode(code)
        }
    }
}

/// Row in the `tag` table. Internal: only `ChronoCore.Tag` crosses the module boundary.
struct TagRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "tag"
    static func databaseUUIDEncodingStrategy(for column: String) -> DatabaseUUIDEncodingStrategy {
        .chronoText
    }

    var id: UUID
    var name: String
    var colorHex: String
    var sortOrder: Int
    var isArchived: Bool
    var createdAt: Date
    var shortCode: String?
    var summary: String?
    var kind: String?
    var weeklyTargetSeconds: Int64?

    init(_ tag: Tag, createdAt: Date) {
        id = tag.id
        name = tag.name
        colorHex = tag.colorHex
        sortOrder = tag.sortOrder
        isArchived = tag.isArchived
        self.createdAt = createdAt
        shortCode = tag.shortCode
        summary = tag.summary
        kind = tag.kind
        weeklyTargetSeconds = tag.weeklyTarget?.components.seconds
    }

    /// Copies every editable field; `id` and `createdAt` stay.
    mutating func apply(_ tag: Tag) {
        self = TagRecord(tag, createdAt: createdAt)
    }

    var tag: Tag {
        Tag(
            id: id, name: name, colorHex: colorHex, sortOrder: sortOrder, isArchived: isArchived,
            shortCode: shortCode, summary: summary, kind: kind,
            weeklyTarget: weeklyTargetSeconds.map { .seconds($0) })
    }
}
