import ChronoCore
import Foundation
import Testing

/// Spec session-start-edit: moving the start of the running or paused session.
@Suite("TimerRules.movingStart")
struct MovingStartRulesTests {
    private func session(pauses: [Pause] = [], pausedSince: Date? = nil) -> ActiveSession {
        ActiveSession(title: "Focus", firstStartedAt: at(0), pauses: pauses, pausedSince: pausedSince)
    }

    @Test("Earlier: the start moves and the active time grows by the same amount")
    func earlier() throws {
        let moved = try TimerRules.movingStart(of: session(), to: at(-10), at: at(12))
        #expect(moved.firstStartedAt == at(-10))
        #expect(TimerRules.activeDuration(of: moved, at: at(12)) == .minutes(22))
    }

    @Test("Later: the start moves; a start after now is refused")
    func laterAndFuture() throws {
        let moved = try TimerRules.movingStart(of: session(), to: at(5), at: at(12))
        #expect(TimerRules.activeDuration(of: moved, at: at(12)) == .minutes(7))
        #expect(throws: TimerError.startInFuture) { try TimerRules.movingStart(of: session(), to: at(13), at: at(12)) }
        #expect(try TimerRules.movingStart(of: session(), to: at(12), at: at(12)).firstStartedAt == at(12))
    }

    @Test("The same start changes nothing")
    func same() throws {
        #expect(try TimerRules.movingStart(of: session(), to: at(0), at: at(12)) == session())
    }

    @Test("A paused session: a start at or after the open pause is refused, an earlier one is accepted")
    func paused() throws {
        let paused = session(pausedSince: at(30))
        #expect(throws: TimerError.startAfterEnd) { try TimerRules.movingStart(of: paused, to: at(30), at: at(40)) }
        #expect(throws: TimerError.startAfterEnd) { try TimerRules.movingStart(of: paused, to: at(35), at: at(40)) }
        #expect(try TimerRules.movingStart(of: paused, to: at(20), at: at(40)).firstStartedAt == at(20))
    }

    @Test("A pause wholly before the new start is removed and one crossing it is clipped")
    func pausesFollow() throws {
        let pauses = [Pause(startedAt: at(5), endedAt: at(10)), Pause(startedAt: at(20), endedAt: at(25))]
        let clipped = try TimerRules.movingStart(of: session(pauses: pauses), to: at(8), at: at(40))
        #expect(clipped.pauses.map(\.startedAt) == [at(8), at(20)])
        #expect(clipped.pauses[0].id == pauses[0].id)
        let dropped = try TimerRules.movingStart(of: session(pauses: pauses), to: at(15), at: at(40))
        #expect(dropped.pauses.map(\.id) == [pauses[1].id])
        let untouched = try TimerRules.movingStart(of: session(pauses: pauses), to: at(-5), at: at(40))
        #expect(untouched.pauses == pauses)
    }

    @Test("A clipped session still validates")
    func validates() throws {
        let pauses = [Pause(startedAt: at(5), endedAt: at(10))]
        let moved = try TimerRules.movingStart(of: session(pauses: pauses), to: at(7), at: at(40))
        #expect(throws: Never.self) { try moved.validated() }
    }
}

@Suite("TimerService.moveStart", .timeLimit(.minutes(1)))
struct MoveStartServiceTests {
    @Test("Moving the start saves once and returns what is stored")
    func movesAndSaves() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(12)
        let moved = try await harness.service.moveStart(to: at(-10))
        #expect(try await harness.stores.activeSession.load() == moved)
        #expect(moved.firstStartedAt == at(-10))
    }

    @Test("The old name is stale afterwards: every command that expects it is refused and changes nothing")
    func oldTokenIsStale() async throws {
        let harness = try await ServiceHarness()
        let first = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(12)
        let moved = try await harness.service.moveStart(to: at(-10), expecting: first.firstStartedAt)
        await #expect(throws: TimerError.sessionChanged) {
            try await harness.service.moveStart(to: at(-20), expecting: first.firstStartedAt)
        }
        await #expect(throws: TimerError.sessionChanged) {
            _ = try await harness.service.removeIdle(from: at(5), expecting: first.firstStartedAt)
        }
        await #expect(throws: TimerError.sessionChanged) {
            _ = try await harness.service.commit(expecting: first.firstStartedAt)
        }
        #expect(try await harness.stores.activeSession.load() == moved)
        _ = try await harness.service.moveStart(to: at(-20), expecting: moved.firstStartedAt)
    }

    @Test("A refused move writes nothing")
    func refusedWritesNothing() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(12)
        let before = harness.sessions.writeCount
        await #expect(throws: TimerError.startInFuture) { try await harness.service.moveStart(to: at(13)) }
        #expect(harness.sessions.writeCount == before)
    }

    @Test("Without a session the move is refused")
    func noSession() async throws {
        let harness = try await ServiceHarness()
        await #expect(throws: TimerError.noActiveSession) { try await harness.service.moveStart(to: at(-1)) }
    }

    @Test("The editor's Save applies a new start with the pause edits, or nothing")
    func applyWithStart() async throws {
        let harness = try await ServiceHarness()
        let started = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(60)
        let edit = SessionEdit(
            session: started.firstStartedAt, draft: SessionDraft(title: "Focus"),
            addedPauses: [DateInterval(start: at(-8), end: at(-5))], startedAt: at(-10))
        let applied = try await harness.service.apply(edit)
        #expect(applied.firstStartedAt == at(-10))
        #expect(applied.pauses.map(\.startedAt) == [at(-8)])

        let bad = SessionEdit(
            session: applied.firstStartedAt, draft: SessionDraft(title: "Changed"), startedAt: at(61))
        await #expect(throws: TimerError.startInFuture) { try await harness.service.apply(bad) }
        #expect(try await harness.stores.activeSession.load() == applied)
    }

    @Test("Moving the start later clips the pauses the same edit leaves outside")
    func applyLaterStart() async throws {
        let harness = try await ServiceHarness()
        let started = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(60)
        let edit = SessionEdit(
            session: started.firstStartedAt, draft: SessionDraft(title: "Focus"),
            addedPauses: [DateInterval(start: at(5), end: at(15))], startedAt: at(10))
        let applied = try await harness.service.apply(edit)
        #expect(applied.pauses.map(\.startedAt) == [at(10)])
        #expect(applied.pauses.map(\.endedAt) == [at(15)])
    }
}
