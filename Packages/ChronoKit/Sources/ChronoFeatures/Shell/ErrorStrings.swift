import ChronoCore
import Foundation

/// Why something failed, in words a person can read (NFR MN5). Every screen's "Couldn't …: reason" message takes its
/// reason from here, never from `String(describing:)`, which would show Swift type names.
enum ErrorStrings {
    static func reason(_ error: any Error) -> String {
        switch error {
        case let error as PersistenceError: persistence(error)
        case let error as TimerError: timer(error)
        case let error as BackupError: backup(error)
        case is ManualEntryProblem, is EntryValidationError: TrackerStrings.problem(error)
        default: error.localizedDescription
        }
    }

    private static func persistence(_ error: PersistenceError) -> String {
        switch error {
        case .duplicateTagName: String(localized: "Another tag already has this name.", bundle: .module)
        case .duplicateShortCode: String(localized: "Another tag already uses this short code.", bundle: .module)
        case .notFound: String(localized: "It no longer exists.", bundle: .module)
        case .duplicateID: String(localized: "It has already been saved.", bundle: .module)
        case .invalidEntry(let problem): TrackerStrings.problem(problem)
        case .invalidTag: String(localized: "The tag isn't valid.", bundle: .module)
        case .unknownTag: String(localized: "A tag it uses no longer exists.", bundle: .module)
        case .unreadableSetting: String(localized: "A saved setting can't be read.", bundle: .module)
        case .invalidTargetOverride: String(localized: "The day's target is out of range.", bundle: .module)
        case .invalidHolidayData: String(localized: "The holiday data isn't valid.", bundle: .module)
        case .storageUnavailable: String(localized: "Chrono's data can't be reached.", bundle: .module)
        }
    }

    private static func timer(_ error: TimerError) -> String {
        switch error {
        case .noActiveSession, .sessionChanged: TrackerStrings.sessionEnded
        case .notRunning: String(localized: "The timer isn't running.", bundle: .module)
        case .pauseNotFound: String(localized: "That pause no longer exists.", bundle: .module)
        case .persistence(let inner): persistence(inner)
        default: TrackerStrings.problem(error)
        }
    }

    private static func backup(_ error: BackupError) -> String {
        switch error {
        case .notADatabase: String(localized: "The file isn't a readable database.", bundle: .module)
        case .notChrono: String(localized: "The file isn't a Chrono database.", bundle: .module)
        case .newerSchema: String(localized: "The file was made by a newer version of Chrono.", bundle: .module)
        case .fileFailure(let reason): reason
        }
    }
}
