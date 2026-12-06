import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

@Suite("Error reasons in words (NFR MN5)")
struct ErrorStringsTests {
    @Test("Backup errors keep their own words, and a file failure its reason")
    func backup() {
        #expect(ErrorStrings.reason(BackupError.notADatabase("x")).contains("isn't a readable database"))
        #expect(ErrorStrings.reason(BackupError.notChrono).contains("isn't a Chrono database"))
        #expect(ErrorStrings.reason(BackupError.newerSchema).contains("newer version"))
        #expect(ErrorStrings.reason(BackupError.fileFailure("disk full")) == "disk full")
    }

    @Test("Store and timer errors read as sentences, never as Swift type names")
    func storeAndTimer() {
        let errors: [any Error] = [
            PersistenceError.duplicateTagName("x"), PersistenceError.duplicateShortCode("x"),
            PersistenceError.notFound, PersistenceError.duplicateID(UUID()),
            PersistenceError.invalidEntry(.titleTooLong(maximum: 1)), PersistenceError.invalidTag(.emptyName),
            PersistenceError.unknownTag(UUID()), PersistenceError.unreadableSetting(key: "x"),
            PersistenceError.invalidTargetOverride, PersistenceError.invalidHolidayData,
            PersistenceError.storageUnavailable(path: "/x", underlying: "y"), TimerError.noActiveSession,
            TimerError.notRunning, TimerError.pauseNotFound, TimerError.persistence(.notFound),
            TimerError.tooShort(minimum: .minutes(1)), ManualEntryProblem.inFuture, EntryValidationError.pausesOverlap,
        ]
        for error in errors {
            let reason = ErrorStrings.reason(error)
            #expect(!reason.isEmpty)
            #expect(!reason.contains("Error"), "\(reason)")
            #expect(reason.hasSuffix("."), "\(reason)")
        }
        #expect(ErrorStrings.reason(TimerError.sessionChanged) == TrackerStrings.sessionEnded)
        #expect(
            ErrorStrings.reason(PersistenceError.invalidEntry(.titleTooLong(maximum: 1))) == TrackerStrings.titleTooLong
        )
    }

    @Test("Anything else falls back to the system's description")
    func other() {
        let error = CocoaError(.fileWriteOutOfSpace)
        #expect(ErrorStrings.reason(error) == error.localizedDescription)
    }
}
