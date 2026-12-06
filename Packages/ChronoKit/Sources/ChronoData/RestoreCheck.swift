import ChronoCore
import Foundation
import GRDB
import os

/// The full check a file must pass before it may replace the database (spec data-portability D5, D6).
///
/// A restore file comes from outside, so passing `FileBackupStore.verify` (intact, Chrono's tables, not newer) is not
/// enough: a file with a missing column, a smuggled trigger or a row that doesn't decode would pass it and then stop
/// Chrono at every launch, or quietly change what it stores. This check opens the file with `trusted_schema = OFF`,
/// migrates a scratch copy in memory, compares its schema with a fresh database's, and reads every row back through
/// the stores' own decoding and rules.
enum RestoreCheck {
    /// Throws `BackupError.notChrono` when the file at `url` can't safely become the database.
    static func ensureUsable(_ url: URL) throws(BackupError) {
        do {
            let source = try DatabaseQueue(
                path: url.path(percentEncoded: false), configuration: untrusted(readOnly: true))
            defer { try? source.close() }  // best-effort: the read-only handle holds nothing to flush
            try source.read(ensureKnownMigrationPrefix)
            let scratch = try DatabaseQueue(configuration: untrusted(readOnly: false))
            try source.backup(to: scratch)
            try Migrations.migrator.migrate(scratch)
            try ensureFreshSchema(scratch)
            try scratch.read(readEverything)
        } catch let error as BackupError {
            throw error
        } catch {
            logger.error("Restore check refused the file: \(String(describing: error), privacy: .private)")
            throw .notChrono
        }
    }

    /// A configuration whose connections never run SQL functions from the schema (triggers, views, defaults).
    private static func untrusted(readOnly: Bool) -> Configuration {
        var configuration = Configuration()
        configuration.readonly = readOnly
        configuration.prepareDatabase { db in try db.execute(sql: "PRAGMA trusted_schema = OFF") }
        return configuration
    }

    /// The applied migrations are the first ones of this Chrono, in full: none missing in between, none unknown.
    private static func ensureKnownMigrationPrefix(_ db: Database) throws {
        guard try db.tableExists(migrationTable) else { throw Refusal("no migration record") }
        let applied = try String.fetchSet(db, sql: "SELECT identifier FROM \(migrationTable)")
        let known = Migrations.migrator.migrations
        guard !applied.isEmpty, applied == Set(known.prefix(applied.count)) else {
            throw Refusal("migration record \(applied.sorted()) is not a prefix of \(known)")
        }
    }

    /// After migrating, the file holds exactly what a fresh database holds: same tables, indexes, triggers and views,
    /// each with the same definition.
    private static func ensureFreshSchema(_ scratch: DatabaseQueue) throws {
        let reference = try DatabaseQueue()
        try Migrations.migrator.migrate(reference)
        let expected = try reference.read(schema)
        let found = try scratch.read(schema)
        guard found == expected else {
            let extra = found.subtracting(expected).map(\.name).sorted()
            let missing = expected.subtracting(found).map(\.name).sorted()
            throw Refusal("schema differs: unexpected \(extra), missing or changed \(missing)")
        }
    }

    private struct SchemaObject: Hashable {
        let type: String
        let name: String
        let sql: String?
    }

    private static func schema(_ db: Database) throws -> Set<SchemaObject> {
        let rows = try Row.fetchAll(db, sql: "SELECT type, name, sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%'")
        return Set(
            try rows.map { row in
                SchemaObject(
                    type: try row.decode(String.self, forColumn: "type"),
                    name: try row.decode(String.self, forColumn: "name"),
                    sql: try row.decode(String?.self, forColumn: "sql"))
            })
    }

    /// Reads every row the app will read, through the stores' decoding, and applies the stores' rules.
    private static func readEverything(_ db: Database) throws {
        let everything = DateInterval(start: .distantPast, end: .distantFuture)
        for entry in try GRDBEntryStore.fetchEntries(db, overlapping: everything) {
            _ = try EntryRules.validate(entry)
        }
        for tag in try GRDBTagStore.fetchTags(db, includeArchived: true) {
            _ = try tag.validated()
        }
        if let session = try GRDBActiveSessionStore.fetchSession(db) {
            _ = try ActiveSessionRules.validate(session)
        }
        for target in try GRDBTargetOverrideStore.fetchAll(db).values {
            try TargetOverrideRules.validate(target)
        }
        _ = try GRDBDayOffStore.fetchAll(db)  // every kind and day must read back
        try HolidayStoreRules.validate(try GRDBHolidayStore.fetchCountries(db))
        let holidays = try GRDBHolidayStore.fetchAll(db)
        guard
            holidays.allSatisfy({
                HolidayStoreRules.isValidName($0.name) && HolidayStoreRules.isValidName($0.localName)
            })
        else { throw Refusal("a holiday name is out of range") }
    }

    private struct Refusal: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    /// GRDB's table of applied migrations.
    private static let migrationTable = "grdb_migrations"
    private static let logger = LogCategory.portability.logger
}
