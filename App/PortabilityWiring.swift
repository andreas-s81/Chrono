import AppKit
import ChronoCore
import ChronoData
import ChronoFeatures
import Foundation

/// The backup and export module, built once at launch (spec data-portability).
struct PortabilityDependencies {
    let model: PortabilityViewModel
    let scheduler: BackupScheduler
    let backupFolder: URL
    /// The snapshot "On Quit" makes. Safe to run off the main actor.
    let quitSnapshot: @Sendable () async -> Void

    /// Shows the backup folder in Finder (the folder is created first, so there is always something to show).
    func reveal() {
        // best-effort: if it can't be made Finder just opens what exists
        try? FileManager.default.createDirectory(at: backupFolder, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([backupFolder])
    }
}

@MainActor
enum PortabilityWiring {
    /// `Application Support/Chrono/Backups` for the real database. An in-memory launch (UI tests) keeps its
    /// snapshots in a temporary folder emptied at every launch, so it never reads or writes the real ones (D13).
    static func make(
        database: AppDatabase, stores: Stores, time: any TimeSource, calendar: Calendar, folders: BackupFolders,
        notice: RestoreNotice?
    ) -> PortabilityDependencies {
        let backups = FileBackupStore(database: database, folder: folders.backups, restoreFolder: folders.restore)
        let scheduler = BackupScheduler(store: backups, settings: stores.settings, time: time, calendar: calendar)
        let model = PortabilityViewModel(
            stores: stores, backups: backups, scheduler: scheduler, time: time, calendar: calendar,
            launchNotice: notice, quit: { NSApp.terminate(nil) })
        let settings = stores.settings
        return PortabilityDependencies(
            model: model, scheduler: scheduler, backupFolder: folders.backups,
            quitSnapshot: { await BackupScheduler.quitSnapshot(store: backups, settings: settings, time: time) })
    }

    /// Where an applied restore reports to the screen.
    static func notice(for outcome: PendingRestore.Outcome) -> RestoreNotice? {
        switch outcome {
        case .none: nil
        case .restored: .restored
        case .failed(let reason, _): .failed(reason)
        }
    }
}

/// The two folders the backup store uses.
struct BackupFolders {
    /// Where the snapshots are.
    let backups: URL
    /// Where the candidate and pending restore files are: beside the database file.
    let restore: URL

    /// Beside `database`, inside the container.
    static func onDisk(beside database: URL) -> BackupFolders {
        let folder = database.deletingLastPathComponent()
        return BackupFolders(backups: folder.appending(path: "Backups"), restore: folder)
    }

    /// A temporary folder of its own, emptied now.
    static func inMemory() -> BackupFolders {
        let folder = FileManager.default.temporaryDirectory.appending(path: "chrono-in-memory-backups")
        // best-effort: a leftover folder is only stale test data
        try? FileManager.default.removeItem(at: folder)
        return BackupFolders(backups: folder.appending(path: "Backups"), restore: folder)
    }
}
