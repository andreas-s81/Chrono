import ChronoCore
import Foundation
import os

/// Applies a staged restore at launch, before the database is opened (spec data-portability D6).
///
/// The current database is never deleted: it is moved, with its `-wal` and `-shm`, into `Replaced/`.
/// A pending file that can't be used is renamed out of the way so it isn't retried at every launch.
public enum PendingRestore {
    public static let pendingFileName = "pending-restore.sqlite"
    public static let candidateFileName = "restore-candidate.sqlite"
    public static let replacedFolderName = "Replaced"
    private static let sidecarSuffixes = ["-wal", "-shm"]

    /// A restore that was applied: where the previous database went, and the exact files moved there.
    public struct Applied: Sendable, Equatable {
        public let replacedTo: URL
        /// Each moved file: where it was, and where it is now in `replacedTo`.
        let moves: [Move]
    }

    struct Move: Sendable, Equatable {
        let from: URL
        let to: URL
    }

    public enum Outcome: Sendable, Equatable {
        /// Nothing was staged.
        case none
        /// The staged file is now the database.
        case restored(Applied)
        /// The staged file wasn't used; the current database is untouched. It was renamed to `keptAs` when possible.
        case failed(reason: String, keptAs: URL?)
    }

    /// Applies the pending file beside `database` if there is one.
    public static func apply(beside database: URL, now: Date) -> Outcome {
        let folder = database.deletingLastPathComponent()
        let pending = folder.appendingPathComponent(pendingFileName)
        guard FileManager.default.fileExists(atPath: pending.path(percentEncoded: false)) else { return .none }
        do {
            try FileBackupStore.verify(pending)
            try RestoreCheck.ensureUsable(pending)
        } catch {
            return failed("The staged file didn't pass verification: \(error)", file: pending, now: now)
        }
        let replaced = folder.appendingPathComponent(replacedFolderName)
        var moves: [Move] = []
        do {
            try FileManager.default.createDirectory(at: replaced, withIntermediateDirectories: true)
            // The pending file's own date, so a retry after a crash mid-swap files everything under one name.
            let stamp = SnapshotName.stamp(creationDate(of: pending) ?? now)
            for suffix in [""] + sidecarSuffixes {
                let source = URL(fileURLWithPath: database.path(percentEncoded: false) + suffix)
                guard FileManager.default.fileExists(atPath: source.path(percentEncoded: false)) else { continue }
                let target = replaced.appendingPathComponent("chrono-\(stamp).sqlite\(suffix)")
                try FileManager.default.moveItem(at: source, to: target)
                moves.append(Move(from: source, to: target))
            }
            try FileManager.default.moveItem(at: pending, to: database)
        } catch {
            undo(moves)
            return failed("Replacing the database failed: \(error)", file: pending, now: now)
        }
        logger.notice("Restore applied; the previous database is in \(replaced.lastPathComponent, privacy: .public)")
        return .restored(Applied(replacedTo: replaced, moves: moves))
    }

    /// Undoes an applied restore whose database then failed to open: the restored file (and any sidecars it grew) is
    /// renamed to `failed-restore-…` and the previous database comes back from `Replaced/` (spec D6).
    public static func revert(_ applied: Applied, database: URL, reason: String, now: Date) -> Outcome {
        FileBackupStore.removeSidecars(of: database)
        let outcome = failed(reason, file: database, now: now)
        undo(applied.moves)
        return outcome
    }

    /// Removes what an interrupted run left beside `database` and in `backups`: half-written `.partial` snapshots
    /// and a prepared restore candidate that was never committed (spec D6). Best-effort; nothing else is touched.
    public static func removeLeftovers(beside database: URL, backups: URL) {
        let folder = database.deletingLastPathComponent()
        FileBackupStore.removeFiles(of: folder.appendingPathComponent(candidateFileName))
        // best-effort: a missing backups folder holds nothing to remove
        let names = (try? FileManager.default.contentsOfDirectory(atPath: backups.path(percentEncoded: false))) ?? []
        for name in names where SnapshotName.isPartial(name) {
            FileBackupStore.removeFiles(of: backups.appendingPathComponent(name))
            logger.notice("Removed an unfinished snapshot: \(name, privacy: .public)")
        }
    }

    private static func undo(_ moves: [Move]) {
        for step in moves.reversed() {
            // best-effort: undo; the files are still where they were moved to
            try? FileManager.default.moveItem(at: step.to, to: step.from)
        }
    }

    private static func creationDate(of url: URL) -> Date? {
        // best-effort: without a creation date the launch time names the moved files
        try? url.resourceValues(forKeys: [.creationDateKey]).creationDate
    }

    private static func failed(_ reason: String, file: URL, now: Date) -> Outcome {
        logger.error("Restore not applied: \(reason, privacy: .private)")
        let kept = file.deletingLastPathComponent()
            .appendingPathComponent("failed-restore-\(SnapshotName.stamp(now)).sqlite")
        do {
            try FileManager.default.moveItem(at: file, to: kept)
            return .failed(reason: reason, keptAs: kept)
        } catch {
            return .failed(reason: reason, keptAs: nil)
        }
    }

    private static let logger = LogCategory.portability.logger
}
