import ChronoCore
import Foundation
import Testing

private let tenAM = Date(timeIntervalSince1970: 1_800_000_000)

private func at(minutes: Double) -> Date {
    tenAM.addingTimeInterval(minutes * 60)
}

private func pause(_ from: Double, _ to: Double, _ kind: PauseKind = .manual) -> Pause {
    Pause(startedAt: at(minutes: from), endedAt: at(minutes: to), kind: kind)
}

/// 10:00–12:00 with the given pauses and active time.
private func entry(pauses: [Pause], active: Duration) -> TimeEntry {
    TimeEntry(
        title: "Focus", startedAt: tenAM, endedAt: at(minutes: 120), activeDuration: active, pauses: pauses)
}

@Suite("Pause")
struct PauseModelTests {
    @Test("A pause's duration is its length to the millisecond")
    func duration() {
        let pause = Pause(startedAt: tenAM, endedAt: tenAM.addingTimeInterval(90.25), kind: .idle)
        #expect(pause.duration == .milliseconds(90_250))
    }

    @Test("The kinds are manual and idle, in that order")
    func kinds() {
        #expect(PauseKind.allCases == [.manual, .idle])
        #expect(PauseKind.allCases.map(\.rawValue) == ["manual", "idle"])
    }

    @Test("A new pause is manual and gets its own id")
    func defaults() {
        let first = Pause(startedAt: tenAM, endedAt: at(minutes: 1))
        let second = Pause(startedAt: tenAM, endedAt: at(minutes: 1))
        #expect(first.kind == .manual)
        #expect(first.id != second.id)
    }
}

@Suite("TimeEntry pause validation")
struct TimeEntryPauseValidationTests {
    @Test("An entry with no pauses stays valid")
    func noPauses() throws {
        let original = entry(pauses: [], active: .seconds(3_600))
        #expect(try original.validated() == original)
    }

    @Test("Two pauses: active time up to the span minus the pauses is valid")
    func twoPauses() throws {
        let pauses = [pause(30, 45), pause(60, 80)]
        let validated = try entry(pauses: pauses, active: .seconds(85 * 60)).validated()
        #expect(validated.pauses == pauses)
    }

    @Test("Pauses come back sorted by start")
    func sorted() throws {
        let late = pause(60, 80)
        let early = pause(30, 45, .idle)
        let validated = try entry(pauses: [late, early], active: .seconds(85 * 60)).validated()
        #expect(validated.pauses == [early, late])
    }

    @Test("Touching pauses are valid")
    func touching() throws {
        _ = try entry(pauses: [pause(30, 45), pause(45, 60, .idle)], active: .seconds(90 * 60)).validated()
    }

    @Test("A pause of zero or negative length is invalid")
    func emptyPause() {
        #expect(throws: EntryValidationError.emptyPause) {
            try entry(pauses: [pause(30, 30)], active: .seconds(60)).validated()
        }
        #expect(throws: EntryValidationError.emptyPause) {
            try entry(pauses: [pause(40, 30)], active: .seconds(60)).validated()
        }
    }

    @Test("Overlapping pauses are invalid")
    func overlapping() {
        #expect(throws: EntryValidationError.pausesOverlap) {
            try entry(pauses: [pause(30, 45), pause(40, 50)], active: .seconds(60)).validated()
        }
    }

    @Test("A pause outside the entry is invalid, at either end")
    func outsideSpan() {
        #expect(throws: EntryValidationError.pauseOutsideSpan) {
            try entry(pauses: [pause(-5, 10)], active: .seconds(60)).validated()
        }
        #expect(throws: EntryValidationError.pauseOutsideSpan) {
            try entry(pauses: [pause(110, 125)], active: .seconds(60)).validated()
        }
    }

    @Test("A pause may start at the entry's start and end at its end")
    func edges() throws {
        _ = try entry(pauses: [pause(0, 10), pause(110, 120)], active: .seconds(100 * 60)).validated()
    }

    @Test("Active time longer than the span minus the pauses is invalid")
    func tooMuchActiveTime() {
        #expect(throws: EntryValidationError.activeDurationExceedsSpan) {
            try entry(pauses: [pause(30, 45), pause(60, 80)], active: .seconds(85 * 60 + 1)).validated()
        }
    }

    @Test("Less active time than span minus pauses is valid (lunch deduction, v1 entries)")
    func lessActiveTime() throws {
        _ = try entry(pauses: [pause(30, 45)], active: .seconds(60 * 60)).validated()
    }
}

@Suite("ActiveSession pause validation")
struct ActiveSessionPauseValidationTests {
    private func session(pauses: [Pause], pausedSince: Date? = nil) -> ActiveSession {
        ActiveSession(title: "Focus", firstStartedAt: tenAM, pauses: pauses, pausedSince: pausedSince)
    }

    @Test("A running session's pauses are open-ended after the start, and come back sorted")
    func runningSession() throws {
        let early = pause(30, 45, .idle)
        let late = pause(60, 80)
        let validated = try session(pauses: [late, early]).validated()
        #expect(validated.pauses == [early, late])
        #expect(validated.pauses.map(\.kind) == [.idle, .manual])
        #expect(validated.lastBoundary == at(minutes: 80))
    }

    @Test("Without pauses, the last boundary is the start")
    func lastBoundaryWithoutPauses() {
        #expect(session(pauses: []).lastBoundary == tenAM)
    }

    @Test("A pause before the start is invalid")
    func pauseBeforeStart() {
        #expect(throws: EntryValidationError.pauseOutsideSpan) {
            try session(pauses: [pause(-10, 5)]).validated()
        }
    }

    @Test("A paused session's open pause may not start before its last finished pause ends")
    func pausedSinceBeforeLastPause() throws {
        #expect(throws: EntryValidationError.pauseOutsideSpan) {
            try session(pauses: [pause(30, 45)], pausedSince: at(minutes: 40)).validated()
        }
        _ = try session(pauses: [pause(30, 45)], pausedSince: at(minutes: 45)).validated()
    }

    @Test("A session paused before it started is invalid")
    func pausedBeforeStart() {
        #expect(throws: EntryValidationError.endBeforeStart) {
            try session(pauses: [], pausedSince: at(minutes: -1)).validated()
        }
    }

    @Test("Overlapping and empty pauses are invalid in a session too")
    func overlappingAndEmpty() {
        #expect(throws: EntryValidationError.pausesOverlap) {
            try session(pauses: [pause(30, 45), pause(40, 50)]).validated()
        }
        #expect(throws: EntryValidationError.emptyPause) {
            try session(pauses: [pause(30, 30)]).validated()
        }
    }
}
