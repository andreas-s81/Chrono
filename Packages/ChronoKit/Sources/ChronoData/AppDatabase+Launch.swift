import ChronoCore
import Foundation

extension AppDatabase {
    /// What opening the database at launch did about a staged restore.
    public struct Launch {
        public let database: AppDatabase
        public let restore: PendingRestore.Outcome
    }

    /// Opens the on-disk database at launch (spec data-portability D6): removes what an interrupted run left behind,
    /// applies a staged restore, and opens the database. A restored database that then fails to open is reverted:
    /// the previous database comes back and opens instead, and the restore reports as failed.
    public static func launch(at url: URL, backups: URL, now: Date) throws(PersistenceError) -> Launch {
        PendingRestore.removeLeftovers(beside: url, backups: backups)
        let outcome = PendingRestore.apply(beside: url, now: now)
        do {
            return Launch(database: try onDisk(at: url), restore: outcome)
        } catch {
            guard case .restored(let applied) = outcome else { throw error }
            let reverted = PendingRestore.revert(
                applied, database: url, reason: "The restored database didn't open: \(error)", now: now)
            return Launch(database: try onDisk(at: url), restore: reverted)
        }
    }
}
