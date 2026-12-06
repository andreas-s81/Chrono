import ChronoCore
import Foundation
import GRDB
import os

/// Opens, migrates and checkpoints Chrono's SQLite database.
///
/// The on-disk store is a WAL `DatabasePool`. The in-memory store (UI tests, `-ChronoInMemoryStore YES`)
/// is a `DatabaseQueue` with the same migrations. Opening never deletes, overwrites or recreates a file.
public final class AppDatabase: Sendable {
    let writer: any DatabaseWriter

    private init(writer: any DatabaseWriter) {
        self.writer = writer
    }

    /// An empty, fully migrated database that lives only in memory.
    public static func inMemory() throws(ChronoCore.PersistenceError) -> AppDatabase {
        try open(path: ":memory:") { try DatabaseQueue(configuration: configuration) }
    }

    /// Opens (or creates) the database file at `url`, creating its folder if needed, and migrates it.
    public static func onDisk(at url: URL) throws(ChronoCore.PersistenceError) -> AppDatabase {
        let path = url.path(percentEncoded: false)
        return try open(path: path) {
            if FileManager.default.fileExists(atPath: path) {
                try inspectReadOnly(path: path)
            } else {
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            }
            return try DatabasePool(path: path, configuration: configuration)
        }
    }

    /// Refuses an existing file that isn't a Chrono database or comes from a newer Chrono,
    /// through a read-only connection, before anything can write to it.
    ///
    /// Needed because opening a `DatabasePool` may write (GRDB recreates a missing WAL by creating and
    /// dropping a table), and that must never happen to a file we are about to refuse.
    private static func inspectReadOnly(path: String) throws {
        var readOnly = configuration
        readOnly.readonly = true
        let queue = try DatabaseQueue(path: path, configuration: readOnly)
        defer { try? queue.close() }  // best-effort: the read-only handle holds nothing to flush
        try queue.read { db in
            _ = try Int.fetchOne(db, sql: "SELECT count(*) FROM sqlite_master")  // throws if not a database
            if try Migrations.migrator.hasBeenSuperseded(db) {
                throw NewerSchemaError()
            }
        }
    }

    /// The SQLite-backed stores, sharing this database.
    public func stores(time: any TimeSource) -> Stores {
        Stores(
            tags: GRDBTagStore(database: self, time: time),
            entries: GRDBEntryStore(database: self, time: time),
            activeSession: GRDBActiveSessionStore(database: self, time: time),
            settings: GRDBSettingsStore(database: self),
            targetOverrides: GRDBTargetOverrideStore(database: self),
            holidays: GRDBHolidayStore(database: self), daysOff: GRDBDayOffStore(database: self))
    }

    /// Writes a consistent copy of the whole database to `url` (SQLite online backup), as one file in
    /// rollback-journal mode: no `-wal` or `-shm` is needed to read it (spec data-portability D5).
    func copy(to url: URL) throws {
        let destination = try DatabaseQueue(path: url.path(percentEncoded: false), configuration: Self.configuration)
        try writer.backup(to: destination)
        try destination.writeWithoutTransaction { db in
            _ = try String.fetchOne(db, sql: "PRAGMA journal_mode = DELETE")
        }
        try destination.close()
    }

    /// Moves all WAL content into the main file and truncates the WAL. Called when the app quits.
    public func checkpoint() throws {
        guard let pool = writer as? DatabasePool else { return }  // in-memory queues have no WAL
        let result = try pool.writeWithoutTransaction { db in try db.checkpoint(.truncate) }
        Self.logger.notice(
            "Checkpoint (truncate) done: \(result.checkpointedFrameCount, privacy: .public) of \(result.walFrameCount, privacy: .public) WAL frames copied, WAL truncated"
        )
    }

    private static var configuration: Configuration {
        var configuration = Configuration()
        configuration.busyMode = .timeout(5)
        return configuration
    }

    private static func open(
        path: String, makeWriter: () throws -> any DatabaseWriter
    ) throws(ChronoCore.PersistenceError) -> AppDatabase {
        do {
            let writer = try makeWriter()
            try Migrations.migrator.migrate(writer)
            let mode = try writer.read { try String.fetchOne($0, sql: "PRAGMA journal_mode") } ?? "unknown"
            logger.notice(
                "Opened database at \(loggedPath(path), privacy: .public) (journal_mode=\(mode, privacy: .public))")
            return AppDatabase(writer: writer)
        } catch {
            logger.error(
                "Opening database at \(loggedPath(path), privacy: .public) failed: \(error, privacy: .private)")
            throw .storageUnavailable(path: path, underlying: String(describing: error))
        }
    }

    /// The path with the home folder shown as `~`, so the public log doesn't carry the user's name.
    static func loggedPath(_ path: String) -> String {
        let home = NSHomeDirectory()
        return path.hasPrefix(home) ? "~" + path.dropFirst(home.count) : path
    }

    private struct NewerSchemaError: Error, CustomStringConvertible {
        var description: String { "The database was created by a newer version of Chrono." }
    }

    private static let logger = LogCategory.persistence.logger
}
