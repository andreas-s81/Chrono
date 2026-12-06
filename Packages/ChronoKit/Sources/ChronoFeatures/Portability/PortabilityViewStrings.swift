import ChronoCore
import Foundation

/// The words on the Backup & Export screen (NFR MN5). The failure messages are in `PortabilityStrings`.
enum PortabilityViewStrings {
    static var subtitle: String {
        String(localized: "Automatic local snapshots and portable exports of your time data.", bundle: .module)
    }
    static var restoreFromFile: String { String(localized: "Restore from File…", bundle: .module) }
    static var runBackupNow: String { String(localized: "Run Backup Now", bundle: .module) }
    static var chooseDatabase: String { String(localized: "Choose a Chrono database", bundle: .module) }

    // Automatic backups
    static var backupsTitle: String { String(localized: "Automatic Local Backups", bundle: .module) }
    static var backupsSubtitle: String {
        String(localized: "Point-in-time copies of your database, kept on this Mac.", bundle: .module)
    }
    static var frequencyTitle: String { String(localized: "Snapshot Frequency", bundle: .module) }
    static var hourly: String { String(localized: "Hourly", bundle: .module) }
    static var daily: String { String(localized: "Daily", bundle: .module) }
    static var weekly: String { String(localized: "Weekly", bundle: .module) }
    static var onQuit: String { String(localized: "On Quit", bundle: .module) }
    static var locationTitle: String { String(localized: "Backup Location", bundle: .module) }
    static var locationDetail: String {
        String(localized: "In Chrono's own folder on this Mac.", bundle: .module)
    }
    static var reveal: String { String(localized: "Reveal in Finder", bundle: .module) }
    static var retentionTitle: String { String(localized: "Retention Policy", bundle: .module) }
    static var retentionDetail: String {
        String(localized: "Manual and “Before Restore” snapshots are never removed automatically.", bundle: .module)
    }
    static func keepLast(_ count: Int) -> String {
        String(localized: "Keep last \(count) snapshots", bundle: .module)
    }
    static var keepAll: String { String(localized: "Keep all snapshots", bundle: .module) }
    static func pruneOlder(_ number: Int) -> String {
        String(localized: "Auto-prune older than \(number) days", bundle: .module)
    }

    // Export
    static var exportTitle: String { String(localized: "Portable Data Export", bundle: .module) }
    static var exportSubtitle: String {
        String(localized: "Files you can read in other tools or keep as an archive.", bundle: .module)
    }
    static var formatTitle: String { String(localized: "Export Format", bundle: .module) }
    static var jsonDetail: String { String(localized: "Full ledger", bundle: .module) }
    static var csvDetail: String { String(localized: "Timesheet", bundle: .module) }
    static var sqliteDetail: String { String(localized: "Raw database", bundle: .module) }
    static var markdownDetail: String { String(localized: "Daily notes", bundle: .module) }
    static var rangeTitle: String { String(localized: "Date Range", bundle: .module) }
    static var allTime: String { String(localized: "Everything", bundle: .module) }
    static var last30Days: String { String(localized: "Last 30 Days", bundle: .module) }
    static var thisQuarter: String { String(localized: "This Quarter", bundle: .module) }
    static var custom: String { String(localized: "Custom", bundle: .module) }
    static var from: String { String(localized: "From", bundle: .module) }
    static var to: String { String(localized: "To", bundle: .module) }
    static var includeTags: String { String(localized: "Include Tags & Projects", bundle: .module) }
    static var includeNotes: String { String(localized: "Include Session Notes", bundle: .module) }
    static var includePauses: String { String(localized: "Include Break & Idle Logs", bundle: .module) }
    static var includeDaysOff: String { String(localized: "Include Days Off", bundle: .module) }
    static var daysOffNotInCSV: String { String(localized: "Days off aren't part of a CSV file.", bundle: .module) }
    static var sqliteNote: String {
        String(
            localized: "A SQLite export always holds everything, so the range and the options above don't apply.",
            bundle: .module)
    }
    static var export: String { String(localized: "Export…", bundle: .module) }

    // History
    static var historyTitle: String { String(localized: "Snapshots History", bundle: .module) }
    static func stored(_ count: Int) -> String { String(localized: "\(count) stored", bundle: .module) }
    static var totalSize: String { String(localized: "Total Size", bundle: .module) }
    static var emptyTitle: String { String(localized: "No snapshots yet", bundle: .module) }
    static var emptyMessage: String {
        String(localized: "Run Backup Now, or wait for the next scheduled one.", bundle: .module)
    }
    static func kind(_ kind: SnapshotKind) -> String {
        switch kind {
        case .hourly: String(localized: "Auto Hourly", bundle: .module)
        case .daily: String(localized: "Auto Daily", bundle: .module)
        case .weekly: String(localized: "Auto Weekly", bundle: .module)
        case .quit: onQuit
        case .manual: SharedStrings.manual
        case .restore: String(localized: "Before Restore", bundle: .module)
        }
    }
    static var restore: String { String(localized: "Restore", bundle: .module) }
    static func restoreLabel(_ date: String) -> String {
        String(localized: "Restore the snapshot from \(date)", bundle: .module)
    }
    static var moreActions: String { String(localized: "More actions", bundle: .module) }
    static var saveCopy: String { String(localized: "Save a Copy…", bundle: .module) }
    static var delete: String { String(localized: "Delete Snapshot", bundle: .module) }
    static var deleteTitle: String { String(localized: "Delete this snapshot?", bundle: .module) }
    static var deleteMessage: String {
        String(localized: "This removes its file from the backup folder.", bundle: .module)
    }

    // Restore
    static var restoreTitle: String { String(localized: "Restore from this backup?", bundle: .module) }
    static func restoreMessage(_ count: Int) -> String {
        String(
            localized:
                "Everything in Chrono (entries, tags, schedule, settings and the running timer) will be replaced by what this backup holds: \(count) entries. Chrono first saves your current data as a “Before Restore” snapshot, then quits. The restore finishes the next time you open Chrono.",
            bundle: .module)
    }
    static var restoreRunning: String {
        String(localized: "The timer that is running now will be replaced too.", bundle: .module)
    }
    static var restoresTimer: String {
        String(
            localized:
                "The backup holds a timer. It will be there when you reopen Chrono, counting from when it started.",
            bundle: .module)
    }
    static var quitAndRestore: String { String(localized: "Quit and Restore", bundle: .module) }
}
