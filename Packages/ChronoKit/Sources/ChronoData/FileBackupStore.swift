import ChronoCore
import Foundation
import GRDB
import os

/// Snapshots as SQLite files in one folder (spec data-portability D2, D5).
///
/// A snapshot is made with SQLite's online backup, so it is consistent while Chrono writes. It is switched
/// to rollback-journal mode and verified read-only before it gets its final name, so it is one
/// self-contained file and a half-written file never carries a snapshot name. An actor, so two snapshots,
/// a restore and a prune never run at the same time on the folder.
public actor FileBackupStore: BackupStore {
    private let database: AppDatabase
    private let folder: URL
    /// Where the candidate and pending restore files live: the folder of the database file.
    private let restoreFolder: URL

    public init(database: AppDatabase, folder: URL, restoreFolder: URL) {
        self.database = database
        self.folder = folder
        self.restoreFolder = restoreFolder
    }

    private var candidate: URL { restoreFolder.appendingPathComponent(PendingRestore.candidateFileName) }
    private var pending: URL { restoreFolder.appendingPathComponent(PendingRestore.pendingFileName) }

    public func snapshots() async throws -> [Snapshot] {
        guard FileManager.default.fileExists(atPath: folder.path(percentEncoded: false)) else { return [] }
        let urls = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.fileSizeKey], options: [])
        return urls.compactMap { url in
            guard let parsed = SnapshotName.parse(url.lastPathComponent) else { return nil }
            // best-effort: a file whose size can't be read shows as 0 bytes
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return Snapshot(
                name: url.lastPathComponent, date: parsed.date, kind: parsed.kind, byteCount: Int64(size))
        }
        .sorted { ($0.date, $0.name) > ($1.date, $1.name) }
    }

    @discardableResult
    public func create(kind: SnapshotKind, at date: Date) async throws -> Snapshot {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let (name, finalURL) = freeName(kind: kind, at: date)
        let partial = folder.appendingPathComponent(SnapshotName.partial(name))
        do {
            try database.copy(to: partial)
            try Self.verify(partial)
            Self.removeSidecars(of: partial)  // the copy's connection may have left a stale -shm
            try FileManager.default.moveItem(at: partial, to: finalURL)
        } catch {
            Self.removeFiles(of: partial)
            Self.logger.error("Snapshot \(name, privacy: .public) failed: \(error, privacy: .private)")
            throw error
        }
        let size = try finalURL.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        Self.logger.notice("Snapshot \(name, privacy: .public) made (\(size, privacy: .public) bytes)")
        return Snapshot(name: name, date: SnapshotName.parse(name)?.date ?? date, kind: kind, byteCount: Int64(size))
    }

    public func contents(of snapshot: Snapshot) async throws -> Data {
        guard SnapshotName.parse(snapshot.name) != nil else {
            throw BackupError.fileFailure("\(snapshot.name) is not a snapshot.")
        }
        do {
            return try Data(contentsOf: folder.appendingPathComponent(snapshot.name))
        } catch {
            throw BackupError.fileFailure(String(describing: error))
        }
    }

    public func databaseCopy() async throws -> Data {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(
            "chrono-export-\(UUID().uuidString).sqlite")
        defer { Self.removeFiles(of: url) }
        try database.copy(to: url)
        try Self.verify(url)
        Self.removeSidecars(of: url)
        return try Data(contentsOf: url)
    }

    public func delete(_ snapshot: Snapshot) async throws {
        // Only exact snapshot names are ever touched, whatever the caller passes.
        guard SnapshotName.parse(snapshot.name) != nil else {
            throw BackupError.fileFailure("\(snapshot.name) is not a snapshot.")
        }
        do {
            try FileManager.default.removeItem(at: folder.appendingPathComponent(snapshot.name))
        } catch {
            throw BackupError.fileFailure(String(describing: error))
        }
    }

    public func prepareRestore(_ source: RestoreSource) async throws -> SnapshotCheck {
        try FileManager.default.createDirectory(at: restoreFolder, withIntermediateDirectories: true)
        Self.removeFiles(of: candidate)
        do {
            switch source {
            case .snapshot(let snapshot):
                // Only exact snapshot names are ever touched, whatever the caller passes.
                guard SnapshotName.parse(snapshot.name) != nil else {
                    throw BackupError.fileFailure("\(snapshot.name) is not a snapshot.")
                }
                try FileManager.default.copyItem(at: folder.appendingPathComponent(snapshot.name), to: candidate)
            case .file(let url):
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                try FileManager.default.copyItem(at: url, to: candidate)
                try Self.copyWriteAheadLog(of: url, to: candidate)
            }
            let check = try Self.verify(candidate)
            try RestoreCheck.ensureUsable(candidate)
            Self.removeSidecars(of: candidate)  // verifying a database copied in WAL mode may have made them
            return check
        } catch let error as BackupError {
            Self.removeFiles(of: candidate)
            throw error
        } catch {
            Self.removeFiles(of: candidate)
            throw BackupError.fileFailure(String(describing: error))
        }
    }

    public func commitRestore(at date: Date) async throws {
        guard FileManager.default.fileExists(atPath: candidate.path(percentEncoded: false)) else {
            throw BackupError.fileFailure("There is no prepared restore.")
        }
        try await create(kind: .restore, at: date)
        Self.removeFiles(of: pending)
        do {
            try FileManager.default.moveItem(at: candidate, to: pending)
        } catch {
            throw BackupError.fileFailure(String(describing: error))
        }
    }

    public func cancelRestore() async throws {
        Self.removeFiles(of: candidate)
        Self.removeFiles(of: pending)
    }

    /// A database file in WAL mode keeps recent commits in `<name>-wal`. Copies it beside the candidate when the
    /// source has one that can be read, then folds it into the candidate, which becomes a single file. When the
    /// WAL can't be read (outside the sandbox's reach) only what the main file holds is restored (spec D6).
    private static func copyWriteAheadLog(of source: URL, to candidate: URL) throws {
        guard let header = try? Data(contentsOf: candidate, options: .mappedIfSafe).prefix(walHeaderEnd),
            header.count == walHeaderEnd, header[walFlagOffset] == walFlag
        else { return }
        let wal = URL(fileURLWithPath: source.path(percentEncoded: false) + "-wal")
        let target = URL(fileURLWithPath: candidate.path(percentEncoded: false) + "-wal")
        // best-effort: without a readable WAL the main file alone is restored
        try? FileManager.default.copyItem(at: wal, to: target)
        do {
            let queue = try DatabaseQueue(path: candidate.path(percentEncoded: false))
            try queue.writeWithoutTransaction { db in _ = try String.fetchOne(db, sql: "PRAGMA journal_mode = DELETE") }
            try queue.close()
        } catch {
            throw BackupError.notADatabase(String(describing: error))
        }
        removeSidecars(of: candidate)
    }

    /// Bytes 18 and 19 of a SQLite header are 2 for a database in WAL mode.
    private static let walFlagOffset = 18
    private static let walHeaderEnd = 20
    private static let walFlag: UInt8 = 2

    /// The first unused name at or after `date` (a second later each time), so nothing is ever overwritten.
    private func freeName(kind: SnapshotKind, at date: Date) -> (String, URL) {
        var moment = date
        while true {
            let name = SnapshotName.make(kind: kind, at: moment)
            let url = folder.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) { return (name, url) }
            moment = moment.addingTimeInterval(1)
        }
    }

    /// Checks a database file read-only: it is SQLite and intact, it is Chrono's, and it is not from a newer Chrono.
    /// Older schemas pass; they migrate forward when opened (spec D5).
    @discardableResult
    static func verify(_ url: URL) throws -> SnapshotCheck {
        var configuration = Configuration()
        configuration.readonly = true
        do {
            let queue = try DatabaseQueue(path: url.path(percentEncoded: false), configuration: configuration)
            defer { try? queue.close() }  // best-effort: the read-only handle holds nothing to flush
            return try queue.read { db in
                let verdict = try String.fetchOne(db, sql: "PRAGMA integrity_check") ?? "no answer"
                guard verdict == "ok" else { throw BackupError.notADatabase(verdict) }
                guard try db.tableExists("timeEntry"), try db.tableExists("tag") else { throw BackupError.notChrono }
                if try Migrations.migrator.hasBeenSuperseded(db) { throw BackupError.newerSchema }
                let count = try Int.fetchOne(db, sql: "SELECT count(*) FROM timeEntry") ?? 0
                let sessions = try Int.fetchOne(db, sql: "SELECT count(*) FROM activeSession") ?? 0
                return SnapshotCheck(entryCount: count, hasSession: sessions > 0)
            }
        } catch let error as BackupError {
            throw error
        } catch {
            throw BackupError.notADatabase(String(describing: error))
        }
    }

    /// Removes a database file and the sidecar files SQLite may have made beside it.
    static func removeFiles(of url: URL) {
        try? FileManager.default.removeItem(at: url)  // best-effort: the file may not exist
        removeSidecars(of: url)
    }

    /// Removes only the `-wal`, `-shm` and `-journal` files beside a database file.
    static func removeSidecars(of url: URL) {
        for suffix in ["-wal", "-shm", "-journal"] {
            let target = URL(fileURLWithPath: url.path(percentEncoded: false) + suffix)
            try? FileManager.default.removeItem(at: target)  // best-effort: the file may not exist
        }
    }

    private static let logger = LogCategory.portability.logger
}
