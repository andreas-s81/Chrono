import ChronoCore
import Foundation
import Synchronization
import Testing

/// Holds the next `load` after it has read, until released: a command caught between reading and saving.
private final class Gate: Sendable {
    private struct State {
        var isArmed = false
        var held: CheckedContinuation<Void, Never>?
    }

    private let state = Mutex(State())

    func arm() { state.withLock { $0.isArmed = true } }

    var isHolding: Bool { state.withLock { $0.held != nil } }

    func pass() async {
        guard state.withLock({ $0.isArmed }) else { return }
        await withCheckedContinuation { continuation in
            state.withLock {
                $0.isArmed = false
                $0.held = continuation
            }
        }
    }

    func release() {
        let held = state.withLock { state in
            defer { state.held = nil }
            return state.held
        }
        held?.resume()
    }
}

private struct GatedSessionStore: ActiveSessionStore {
    let inner: any ActiveSessionStore
    let gate = Gate()

    func load() async throws -> ActiveSession? {
        let session = try await inner.load()
        await gate.pass()
        return session
    }
    func save(_ session: ActiveSession) async throws { try await inner.save(session) }
    func discard() async throws { try await inner.discard() }
    func commit(_ entry: TimeEntry) async throws { try await inner.commit(entry) }
    func commit(_ entry: TimeEntry, thenStart next: ActiveSession) async throws {
        try await inner.commit(entry, thenStart: next)
    }
    func observe() -> AsyncThrowingStream<ActiveSession?, any Error> { inner.observe() }
}

@Suite("TimerService: one command at a time", .timeLimit(.minutes(1)))
struct TimerServiceTurnsTests {
    private let stores = InMemoryStores()
    private let clock = ManualTimeSource(serviceNineAM)

    @Test("A command caught between reading and saving can't overwrite the next one")
    func noOverwrite() async throws {
        let store = GatedSessionStore(inner: stores.activeSession)
        let service = TimerService(activeSession: store, time: clock)
        _ = try await service.start(SessionDraft(title: "Old"))
        clock.now = at(10)

        store.gate.arm()
        let pausing = Task { try await service.pause() }
        while !store.gate.isHolding { await Task.yield() }
        let starting = Task { try await service.start(SessionDraft(title: "New")) }
        // Give the second command every chance to run ahead; with turns it can only wait.
        try await Task.sleep(for: .milliseconds(50))
        store.gate.release()
        _ = try await pausing.value
        _ = try await starting.value

        let session = try #require(try await stores.activeSession.load())
        #expect(session.title == "New")
        #expect(session.isRunning)
    }
}

@Suite("TimerService: naming the session", .timeLimit(.minutes(1)))
struct TimerServiceExpectingTests {
    /// A session started at 09:00, after which another took its place at 10:00.
    private func replaced() async throws -> (ServiceHarness, old: Date) {
        let harness = try await ServiceHarness()
        let old = try await harness.service.start(SessionDraft(title: "Old"))
        harness.clock.now = at(60)
        _ = try await harness.service.start(SessionDraft(title: "New"))
        return (harness, old.firstStartedAt)
    }

    @Test("A command expecting a later start than the stored session's is refused too")
    func expectingLaterStart() async throws {
        let (harness, _) = try await replaced()
        let later = at(200)
        await #expect(throws: TimerError.sessionChanged) { try await harness.service.commit(expecting: later) }
        await #expect(throws: TimerError.sessionChanged) {
            try await harness.service.updateDraft(SessionDraft(title: "x"), expecting: later)
        }
        #expect(try await harness.stores.activeSession.load()?.title == "New")
    }

    @Test("Nothing meant for an ended session touches its successor")
    func successorUntouched() async throws {
        let (harness, old) = try await replaced()
        harness.clock.now = at(90)
        let before = try await harness.stores.activeSession.load()

        await #expect(throws: TimerError.sessionChanged) {
            try await harness.service.updateDraft(SessionDraft(title: "typed late"), expecting: old)
        }
        await #expect(throws: TimerError.sessionChanged) { try await harness.service.commit(expecting: old) }
        await #expect(throws: TimerError.sessionChanged) { try await harness.service.discard(expecting: old) }
        await #expect(throws: TimerError.sessionChanged) {
            try await harness.service.apply(SessionEdit(session: old, draft: SessionDraft()))
        }
        await #expect(throws: TimerError.sessionChanged) {
            try await harness.service.splitAtIdle(from: at(65), resumingAt: at(80), expecting: old)
        }
        await #expect(throws: TimerError.sessionChanged) {
            try await harness.service.removeIdle(from: at(65), until: at(80), expecting: old)
        }
        #expect(try await harness.stores.activeSession.load() == before)

        try await harness.service.discard()
        await #expect(throws: TimerError.sessionChanged) { try await harness.service.commit(expecting: old) }
    }

    @Test("An edit applies draft and pauses together, or not at all")
    func edit() async throws {
        let harness = try await ServiceHarness()
        let started = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(180)
        let withTwo = try await harness.service.apply(
            SessionEdit(
                session: started.firstStartedAt, draft: SessionDraft(title: "Focus"),
                addedPauses: [DateInterval(start: at(10), end: at(20)), DateInterval(start: at(30), end: at(40))]))
        let first = try #require(withTwo.pauses.first)
        let second = try #require(withTwo.pauses.last)
        var moved = second
        moved.endedAt = at(50)

        var edit = SessionEdit(
            session: started.firstStartedAt, draft: SessionDraft(title: "Renamed"), removedPauses: [first.id],
            changedPauses: [moved], addedPauses: [DateInterval(start: at(45), end: at(55))])
        await #expect(throws: TimerError.self) { try await harness.service.apply(edit) }
        #expect(try await harness.stores.activeSession.load() == withTwo)

        edit.addedPauses = [DateInterval(start: at(60), end: at(70))]
        let result = try await harness.service.apply(edit)
        #expect(result.title == "Renamed")
        #expect(result.pauses.map(\.startedAt) == [at(30), at(60)])
        #expect(result.pauses.map(\.endedAt) == [at(50), at(70)])
        #expect(try await harness.stores.activeSession.load() == result)
    }
}

@Suite("TimerEntryUpTo")
struct TimerEntryUpToTests {
    private let entry = TimeEntry(
        title: "Focus", startedAt: at(0), endedAt: at(120), activeDuration: .minutes(75),
        pauses: [Pause(startedAt: at(30), endedAt: at(60), kind: .manual)])

    @Test(
        "Counts the time up to a moment, less the pauses, never past the active time",
        arguments: [
            (-10.0, 0), (0, 0), (20, 20), (45, 30), (60, 30), (90, 60), (110, 75), (120, 75), (500, 75),
        ])
    func upTo(minute: Double, expected: Int) {
        #expect(TimerRules.activeDuration(of: entry, upTo: at(minute)) == .minutes(expected))
    }
}
