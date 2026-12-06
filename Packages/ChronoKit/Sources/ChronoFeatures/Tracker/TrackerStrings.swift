import ChronoCore
import Foundation

/// The tracker's words (NFR MN5).
enum TrackerStrings {
    static var start: String { SharedStrings.start }
    static var cancel: String { SharedStrings.cancel }
    static var pause: String { String(localized: "Pause", bundle: .module) }
    static var resume: String { String(localized: "Resume", bundle: .module) }
    static var logEntry: String { String(localized: "Log Entry", bundle: .module) }
    static var focusItem: String { String(localized: "Current focus item", bundle: .module) }
    static var focusPrompt: String { String(localized: "What are you working on right now?", bundle: .module) }

    static var discard: String { String(localized: "Discard", bundle: .module) }
    static var keepRunning: String { String(localized: "Keep Running", bundle: .module) }
    static var keepFullTime: String { String(localized: "Keep Full Time", bundle: .module) }
    static func deduct(_ amount: String) -> String { SharedStrings.deduct(amount) }
    static func lunchTitle(_ amount: String) -> String {
        String(localized: "Deduct a \(amount) break?", bundle: .module)
    }
    /// "You worked 6h 10m without a break of 45m or more."
    static func lunchMessage(worked: String, deduction: String) -> String {
        String(localized: "You worked \(worked) without a break of \(deduction) or more.", bundle: .module)
    }
    static var tooShortTitle: String { String(localized: "Too short to log", bundle: .module) }
    static func tooShortMessage(_ minimum: String) -> String {
        String(localized: "An entry needs at least \(minimum).", bundle: .module)
    }
    static var discardTitle: String { String(localized: "Discard this session?", bundle: .module) }
    static var discardMessage: String { String(localized: "Its time is not logged.", bundle: .module) }

    static var sessionEnded: String { String(localized: "This session has already ended.", bundle: .module) }
    static func commandFailed(_ reason: String) -> String {
        String(localized: "The timer didn't change: \(reason)", bundle: .module)
    }
    static var failureTitle: String { SharedStrings.timer }
    static var pauseTimer: String { String(localized: "Pause Timer", bundle: .module) }
    static var resumeTimer: String { String(localized: "Resume Timer", bundle: .module) }

    static func loadFailed(_ reason: String) -> String {
        String(localized: "Couldn't load today: \(reason)", bundle: .module)
    }
    static func tagsFailed(_ reason: String) -> String {
        String(localized: "Couldn't load the tags: \(reason)", bundle: .module)
    }
    static func saveFailed(_ reason: String) -> String {
        String(localized: "Couldn't save the entry: \(reason)", bundle: .module)
    }
    static func deleteFailed(_ reason: String) -> String {
        String(localized: "Couldn't delete the entry: \(reason)", bundle: .module)
    }

    static var endNotAfterStart: String { String(localized: "The end must be after the start.", bundle: .module) }
    static var inFuture: String { String(localized: "An entry can't end in the future.", bundle: .module) }
    static var tooShortEntry: String {
        String(localized: "An entry needs at least 1 minute of active time.", bundle: .module)
    }
    static var pausesOverlap: String { String(localized: "Pauses can't overlap.", bundle: .module) }
    static var pauseOutside: String { String(localized: "A pause must lie inside the entry.", bundle: .module) }
    static var pauseEmpty: String { String(localized: "A pause must end after it starts.", bundle: .module) }
    static var titleTooLong: String { String(localized: "The title is too long.", bundle: .module) }
    static var startInFuture: String { String(localized: "The start can't be in the future.", bundle: .module) }
    static var startAfterPause: String {
        String(localized: "The start must be before the pause that is open.", bundle: .module)
    }
    static var overRunningSession: String {
        String(localized: "A timer is running over this time. Log it or stop it first.", bundle: .module)
    }
    static var invalid: String { String(localized: "This can't be saved as it is.", bundle: .module) }

    /// The words for whatever a rule refused.
    static func problem(_ error: any Error) -> String {
        switch error {
        case let problem as ManualEntryProblem:
            switch problem {
            case .endNotAfterStart: endNotAfterStart
            case .inFuture: inFuture
            case .overRunningSession: overRunningSession
            case .tooShort: tooShortEntry
            }
        case let problem as EntryValidationError: validation(problem)
        case let error as TimerError:
            switch error {
            case .invalidPause(let problem), .invalidEntry(let problem): validation(problem)
            case .tooShort: tooShortEntry
            case .startInFuture: startInFuture
            case .startAfterEnd: startAfterPause
            default: invalid
            }
        default: invalid
        }
    }

    private static func validation(_ problem: EntryValidationError) -> String {
        switch problem {
        case .endBeforeStart: endNotAfterStart
        case .emptyPause: pauseEmpty
        case .pausesOverlap: pausesOverlap
        case .pauseOutsideSpan: pauseOutside
        case .titleTooLong: titleTooLong
        case .negativeActiveDuration, .activeDurationExceedsSpan: tooShortEntry
        }
    }
}
