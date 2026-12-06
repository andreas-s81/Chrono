import ChronoCore
import Foundation

/// The words of Backup & Export (NFR MN5). Failure messages first; the screen's own words follow in its views.
enum PortabilityStrings {
    static func backupFailed(_ reason: String) -> String {
        String(localized: "Couldn't make a backup: \(reason)", bundle: .module)
    }
    static func pruneFailed(_ reason: String) -> String {
        String(localized: "Couldn't remove old backups: \(reason)", bundle: .module)
    }
    static func historyFailed(_ reason: String) -> String {
        String(localized: "Couldn't read the backups: \(reason)", bundle: .module)
    }
    static func deleteFailed(_ reason: String) -> String {
        String(localized: "Couldn't delete the backup: \(reason)", bundle: .module)
    }
    static func settingsFailed(_ reason: String) -> String {
        String(localized: "Couldn't save the backup settings: \(reason)", bundle: .module)
    }
    static func restoreRefused(_ reason: String) -> String {
        String(localized: "This can't be restored: \(reason)", bundle: .module)
    }
    static func restoreFailed(_ reason: String) -> String {
        String(localized: "Couldn't start the restore: \(reason)", bundle: .module)
    }
    static func copyFailed(_ reason: String) -> String {
        String(localized: "Couldn't copy the backup: \(reason)", bundle: .module)
    }
    static func exportFailed(_ reason: String) -> String {
        String(localized: "Couldn't export: \(reason)", bundle: .module)
    }
    static var noticeRestored: String {
        String(
            localized: "Your data was restored. The data you had before is kept in the Replaced folder.",
            bundle: .module)
    }
    static func noticeRestoreFailed(_ reason: String) -> String {
        String(localized: "The restore couldn't be applied, so your data is unchanged: \(reason)", bundle: .module)
    }

    private static var notADatabase: String {
        String(localized: "The file isn't a readable database.", bundle: .module)
    }
    private static var notChrono: String { String(localized: "The file isn't a Chrono database.", bundle: .module) }
    private static var newerSchema: String {
        String(localized: "The file was made by a newer version of Chrono.", bundle: .module)
    }

    /// A reason a person can read.
    static func describe(_ error: any Error) -> String {
        switch error as? BackupError {
        case .notADatabase: notADatabase
        case .notChrono: notChrono
        case .newerSchema: newerSchema
        case .fileFailure(let reason): reason
        case nil: String(describing: error)
        }
    }
}
