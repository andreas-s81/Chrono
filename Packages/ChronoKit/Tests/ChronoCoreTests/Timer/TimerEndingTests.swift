import ChronoCore
import Foundation
import Testing

/// 09:00 on the test day; `t(m)` is `m` minutes later.
private let nineAM = Date(timeIntervalSince1970: 1_800_000_000)
private func t(_ minutes: Double) -> Date { nineAM.addingTimeInterval(minutes * 60) }

private let running = TimerRules.start(SessionDraft(title: "Work", notes: "n"), at: nineAM)

/// A session started at 09:00 with a manual pause from `from` to `to` (minutes), running again afterwards.
private func withPause(_ from: Double, _ to: Double) -> ActiveSession {
    TimerRules.resume(TimerRules.pause(running, at: t(from)), at: t(to))
}

@Suite("TimerRules: ending earlier")
struct TimerEndingTests {
    @Test("Ending at 18:30 a session still running the next morning gives an entry 09:00–18:30")
    func overnight() throws {
        let entry = try TimerRules.entry(of: running, endingAt: t(570), at: t(1_400))
        #expect(entry.startedAt == nineAM)
        #expect(entry.endedAt == t(570))
        #expect(entry.activeDuration == .hours(9) + .minutes(30))
        #expect(entry.title == "Work")
        #expect(entry.notes == "n")
    }

    @Test("A pause before the end is kept, one crossing it is clipped, one after it is dropped")
    func pauses() throws {
        let before = try TimerRules.ended(withPause(60, 90), at: t(120), now: t(200))
        #expect(before.pauses.map(\.endedAt) == [t(90)])
        let crossing = try TimerRules.ended(withPause(60, 90), at: t(75), now: t(200))
        #expect(crossing.pauses.map(\.startedAt) == [t(60)])
        #expect(crossing.pauses.map(\.endedAt) == [t(75)])
        let after = try TimerRules.ended(withPause(60, 90), at: t(30), now: t(200))
        #expect(after.pauses.isEmpty)
        #expect(after.pausedSince == t(30))
    }

    @Test("A clipped pause keeps its id and kind, and the active time leaves it out")
    func clippedPauseKeepsIdentity() throws {
        let session = withPause(60, 90)
        let entry = try TimerRules.entry(of: session, endingAt: t(75), at: t(200))
        #expect(entry.pauses.map(\.id) == session.pauses.map(\.id))
        #expect(entry.pauses.map(\.kind) == [.manual])
        #expect(entry.activeDuration == .hours(1))
    }

    @Test("An end after now, or after a paused session's open pause, is clamped to the span's end")
    func clamped() throws {
        #expect(try TimerRules.entry(of: running, endingAt: t(500), at: t(60)).endedAt == t(60))
        let paused = TimerRules.pause(running, at: t(60))
        #expect(try TimerRules.entry(of: paused, endingAt: t(90), at: t(120)).endedAt == t(60))
    }

    @Test("An end before the start is refused; one leaving under a minute is too short")
    func refused() {
        #expect(throws: TimerError.invalidEntry(.endBeforeStart)) {
            try TimerRules.ended(running, at: t(-1), now: t(60))
        }
        #expect(throws: TimerError.tooShort(minimum: TimerRules.minimumCommittable)) {
            try TimerRules.entry(of: running, endingAt: t(0.5), at: t(60))
        }
    }

    @Test("A lunch pause is added to the shorter entry")
    func lunch() throws {
        let lunch = Pause(startedAt: t(180), endedAt: t(225))
        let entry = try TimerRules.entry(of: running, endingAt: t(360), at: t(900), lunch: lunch)
        #expect(entry.activeDuration == .hours(5) + .minutes(15))
        #expect(entry.pauses.map(\.startedAt) == [t(180)])
    }
}

@Suite("TimerService: ending earlier", .timeLimit(.minutes(1)))
struct TimerServiceEndingTests {
    @Test("Commit ending at a time stores that entry and clears the session")
    func commitEndingAt() async throws {
        let harness = try await ServiceHarness()
        let started = try await harness.service.start(SessionDraft(title: "Work"))
        harness.clock.now = at(1_400)
        let entry = try await harness.service.commit(endingAt: at(570), expecting: started.firstStartedAt)
        #expect(entry.endedAt == at(570))
        #expect(try await harness.entries() == [entry])
        #expect(try await harness.stores.activeSession.load() == nil)
    }

    @Test("Commit ending at a time names the session it was asked for")
    func commitEndingAtStale() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Work"))
        await #expect(throws: TimerError.sessionChanged) {
            try await harness.service.commit(endingAt: at(30), expecting: at(-5))
        }
        #expect(try await harness.stores.activeSession.load() != nil)
    }
}
