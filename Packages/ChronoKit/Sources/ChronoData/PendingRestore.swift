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

    public enum Outcome: Sendable, Equatable {
        /// Nothing was staged.
        case none
        /// The staged file is now the database. The previous one is in `replacedTo`.
        case restored(replacedTo: URL)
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
        } catch {
            return failed("The staged file didn't pass verification: \(error)", pending: pending, now: now)
        }
        let replaced = folder.appendingPathComponent(replacedFolderName)
        var moved: [(from: URL, to: URL)] = []
        do {
            try FileManager.default.createDirectory(at: replaced, withIntermediateDirectories: true)
            let stamp = SnapshotName.stamp(now)
            for suffix in [""] + sidecarSuffixes {
                let source = URL(fileURLWithPath: database.path(percentEncoded: false) + suffix)
                guard FileManager.default.fileExists(atPath: source.path(percentEncoded: false)) else { continue }
                let target = replaced.appendingPathComponent("chrono-\(stamp).sqlite\(suffix)")
                try FileManager.default.moveItem(at: source, to: target)
                moved.append((source, target))
            }
            try FileManager.default.moveItem(at: pending, to: database)
        } catch {
            for step in moved.reversed() {
                // best-effort: undo; the files are still where they were moved to
                try? FileManager.default.moveItem(at: step.to, to: step.from)
            }
            return failed("Replacing the database failed: \(error)", pending: pending, now: now)
        }
        logger.notice("Restore applied; the previous database is in \(replaced.lastPathComponent, privacy: .public)")
        return .restored(replacedTo: replaced)
    }

    private static func failed(_ reason: String, pending: URL, now: Date) -> Outcome {
        logger.error("Restore not applied: \(reason, privacy: .public)")
        let kept = pending.deletingLastPathComponent()
            .appendingPathComponent("failed-restore-\(SnapshotName.stamp(now)).sqlite")
        do {
            try FileManager.default.moveItem(at: pending, to: kept)
            return .failed(reason: reason, keptAs: kept)
        } catch {
            return .failed(reason: reason, keptAs: nil)
        }
    }

    private static let logger = LogCategory.persistence.logger
}
