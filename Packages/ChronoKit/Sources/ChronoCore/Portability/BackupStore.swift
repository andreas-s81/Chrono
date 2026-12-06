import Foundation

/// Why a backup, verification or restore step failed (spec data-portability D5, D6).
public enum BackupError: Error, Equatable, Sendable {
    /// The file isn't a SQLite database, or the database is damaged.
    case notADatabase(String)
    /// A database, but not Chrono's.
    case notChrono
    /// Made by a newer Chrono than this one.
    case newerSchema
    /// Copying, moving or reading a file failed.
    case fileFailure(String)
}

/// Where a restore takes its data from (spec data-portability D6).
public enum RestoreSource: Sendable, Equatable {
    case snapshot(Snapshot)
    /// A database file the user chose. The store reads it inside its own security-scoped access.
    case file(URL)
}

/// Snapshots of the whole database in a folder (spec data-portability). Implemented over SQLite files in
/// `ChronoData` and by an in-memory fake for view-model tests.
public protocol BackupStore: Sendable {
    /// The snapshots in the folder, newest first. Files that aren't exact snapshot names are ignored.
    func snapshots() async throws -> [Snapshot]

    /// Makes a verified snapshot of the current database. Never overwrites an existing snapshot; a file that
    /// fails verification is removed and the error thrown.
    @discardableResult
    func create(kind: SnapshotKind, at date: Date) async throws -> Snapshot

    /// Copies the source into the store's own folder and verifies the copy (spec D6, step "verify"). Nothing is
    /// staged yet. Throws a `BackupError` when the source is refused.
    func prepareRestore(_ source: RestoreSource) async throws -> SnapshotCheck

    /// The bytes of one snapshot file, for "Save a Copy…".
    func contents(of snapshot: Snapshot) async throws -> Data

    /// A verified copy of the whole current database as one self-contained file's bytes, for the SQLite export.
    func databaseCopy() async throws -> Data

    /// Removes one snapshot file. Throws `BackupError.fileFailure` when it can't.
    func delete(_ snapshot: Snapshot) async throws

    /// Makes the "Before restore" snapshot and stages the prepared copy so the next launch applies it. If the
    /// safety snapshot fails nothing is staged and the error is thrown.
    func commitRestore(at date: Date) async throws

    /// Drops a prepared or staged restore. Nothing changes if there is none.
    func cancelRestore() async throws
}

extension BackupStore {
    /// Removes what the policy says to remove (spec D4) and returns it. Stops at the first failure.
    @discardableResult
    public func prune(policy: BackupPolicy, now: Date) async throws -> [Snapshot] {
        let removals = RetentionRules.removals(from: try await snapshots(), policy: policy, now: now)
        for snapshot in removals { try await delete(snapshot) }
        return removals
    }
}
