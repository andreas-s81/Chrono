import ChronoCore
import Foundation
import Testing

/// Swift Testing also declares `Tag`; this file means Chrono's.
private typealias Tag = ChronoCore.Tag

private let start = Date(timeIntervalSince1970: 1_800_000_000)

private func entry(
    title: String = "Refactoring telemetry ingestion pipeline",
    start: Date = start,
    span: TimeInterval = 3_600,
    active: Duration = .seconds(3_000)
) -> TimeEntry {
    TimeEntry(
        title: title, startedAt: start, endedAt: start.addingTimeInterval(span),
        activeDuration: active, isBillable: true)
}

private func tag(name: String = "deepwork", colorHex: String = "#ff6b35") -> Tag {
    Tag(name: name, colorHex: colorHex, sortOrder: 0)
}

@Suite("TimeEntry validation")
struct TimeEntryValidationTests {
    @Test("A well-formed entry is valid")
    func wellFormedEntryIsValid() throws {
        let original = entry()
        #expect(try original.validated() == original)
    }

    @Test("An entry ending before it starts is invalid")
    func endBeforeStartIsInvalid() {
        #expect(throws: EntryValidationError.endBeforeStart) {
            try entry(span: -1, active: .zero).validated()
        }
    }

    @Test("A zero-length entry is valid")
    func zeroLengthEntryIsValid() throws {
        _ = try entry(span: 0, active: .zero).validated()
    }

    @Test("Active duration longer than the span is invalid")
    func activeLongerThanSpanIsInvalid() {
        #expect(throws: EntryValidationError.activeDurationExceedsSpan) {
            try entry(span: 60, active: .seconds(61)).validated()
        }
    }

    @Test("Negative active duration is invalid")
    func negativeActiveDurationIsInvalid() {
        #expect(throws: EntryValidationError.negativeActiveDuration) {
            try entry(active: .seconds(-1)).validated()
        }
    }

    @Test("Titles longer than 500 characters are invalid; 500 is fine")
    func titleLengthLimit() throws {
        _ = try entry(title: String(repeating: "a", count: 500)).validated()
        #expect(throws: EntryValidationError.titleTooLong(maximum: 500)) {
            try entry(title: String(repeating: "a", count: 501)).validated()
        }
    }

    @Test("An empty title is valid")
    func emptyTitleIsValid() throws {
        #expect(try entry(title: "").validated().title == "")
    }

    @Test("Validation trims the title and drops sub-second active time")
    func validationNormalizes() throws {
        let raw = entry(title: "  Code review \n", active: .seconds(90) + .milliseconds(750))
        let normalized = try raw.validated()
        #expect(normalized.title == "Code review")
        #expect(normalized.activeDuration == .seconds(90))
    }

    @Test("Validation drops repeated tags, keeping the first occurrence's position")
    func validationDropsRepeatedTags() throws {
        let (a, b) = (UUID(), UUID())
        var raw = entry()
        raw.tagIDs = [b, a, b, a]
        #expect(try raw.validated().tagIDs == [b, a])
    }

    @Test("Span is the wall-clock length between start and end")
    func spanIsWallClockLength() {
        #expect(entry(span: 5_400).span == .seconds(5_400))
    }
}

@Suite("Tag validation")
struct TagValidationTests {
    @Test("Valid names", arguments: ["deepwork", "büro", "deep-work_2", "Engineering", "  trimmed  "])
    func validNames(name: String) throws {
        let validated = try tag(name: name).validated()
        #expect(validated.name == name.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    @Test("Names with spaces or # are invalid", arguments: ["deep work", "#deepwork", "a#b", "tab\there"])
    func namesWithForbiddenCharactersAreInvalid(name: String) {
        #expect(throws: TagValidationError.invalidNameCharacters) {
            try tag(name: name).validated()
        }
    }

    @Test("Empty or blank names are invalid", arguments: ["", "   "])
    func emptyNamesAreInvalid(name: String) {
        #expect(throws: TagValidationError.emptyName) {
            try tag(name: name).validated()
        }
    }

    @Test("Names longer than 40 characters are invalid; 40 is fine")
    func nameLengthLimit() throws {
        _ = try tag(name: String(repeating: "a", count: 40)).validated()
        #expect(throws: TagValidationError.nameTooLong(maximum: 40)) {
            try tag(name: String(repeating: "a", count: 41)).validated()
        }
    }

    @Test("Decomposed umlauts are normalized to their composed form")
    func decomposedUmlautsAreNormalized() throws {
        let decomposed = "bu\u{0308}ro"
        #expect(try tag(name: decomposed).validated().name == "büro")
    }

    @Test("Valid colours", arguments: ["#ff6b35", "#FF6B35", "#000000"])
    func validColors(hex: String) throws {
        _ = try tag(colorHex: hex).validated()
    }

    @Test("Invalid colours", arguments: ["ff6b35", "#ff6b3", "#gg0000", "#ff6b35aa", ""])
    func invalidColors(hex: String) {
        #expect(throws: TagValidationError.invalidColor) {
            try tag(colorHex: hex).validated()
        }
    }

    @Test("New tags default to billable and not archived")
    func defaults() {
        let tag = tag()
        #expect(tag.isDefaultBillable)
        #expect(tag.isArchived == false)
    }
}

@Suite("ActiveSession validation")
struct ActiveSessionValidationTests {
    private func session(accumulated: Duration = .seconds(120), title: String = "Focus") -> ActiveSession {
        ActiveSession(
            title: title, firstStartedAt: start, accumulated: accumulated,
            resumedAt: start.addingTimeInterval(120), isBillable: true)
    }

    @Test("A running session is valid and reports running")
    func runningSessionIsValid() throws {
        let validated = try session().validated()
        #expect(validated.isRunning)
    }

    @Test("A session without resumedAt is paused")
    func sessionWithoutResumeIsPaused() {
        var paused = session()
        paused.resumedAt = nil
        #expect(paused.isRunning == false)
    }

    @Test("Validation drops repeated tags")
    func validationDropsRepeatedTags() throws {
        let tagID = UUID()
        var raw = session()
        raw.tagIDs = [tagID, tagID]
        #expect(try raw.validated().tagIDs == [tagID])
    }

    @Test("Negative accumulated time is invalid")
    func negativeAccumulatedIsInvalid() {
        #expect(throws: EntryValidationError.negativeActiveDuration) {
            try session(accumulated: .seconds(-1)).validated()
        }
    }

    @Test("Titles longer than 500 characters are invalid")
    func titleTooLongIsInvalid() {
        #expect(throws: EntryValidationError.titleTooLong(maximum: 500)) {
            try session(title: String(repeating: "a", count: 501)).validated()
        }
    }
}

@Suite("Model conformances")
struct ModelConformanceTests {
    @Test("Models round-trip through JSON")
    func modelsRoundTripThroughJSON() throws {
        let original = entry()
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(TimeEntry.self, from: data) == original)

        let originalTag = tag()
        let tagData = try JSONEncoder().encode(originalTag)
        #expect(try JSONDecoder().decode(Tag.self, from: tagData) == originalTag)
    }

    @Test("PersistenceError wraps validation errors")
    func persistenceErrorWrapsValidationErrors() {
        #expect(PersistenceError.invalidEntry(.endBeforeStart) != .invalidTag(.emptyName))
    }
}
