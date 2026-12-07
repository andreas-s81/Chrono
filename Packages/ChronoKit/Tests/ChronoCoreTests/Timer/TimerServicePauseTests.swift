import ChronoCore
import Foundation
import Testing

@Suite("TimerService: idle and pauses", .timeLimit(.minutes(1)))
struct TimerServicePauseTests {
    @Test("Criterion 9: removeIdle stores an idle pause and the session keeps running")
    func removeIdle() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(150)
        let session = try await harness.service.removeIdle(from: at(120))
        let stored = try #require(try await harness.stores.activeSession.load())
        #expect(stored == session)
        #expect(stored.pauses.map(\.kind) == [.idle])
        #expect(stored.isRunning)
        #expect(TimerRules.activeDuration(of: stored, at: at(150)) == .hours(2))
    }

    @Test("Criterion 9: splitAtIdle stores the 09:00–11:00 entry and an empty session from 11:30")
    func split() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(150)
        let (committed, next) = try await harness.service.splitAtIdle(from: at(120))
        let entry = try #require(committed)
        #expect(try await harness.entries() == [entry])
        #expect(entry.endedAt == at(120))
        #expect(entry.activeDuration == .hours(2))
        #expect(try await harness.stores.activeSession.load() == next)
        #expect(next == ActiveSession(title: "", firstStartedAt: at(150)))
    }

    @Test("A late answer keeps the work done since the return")
    func lateAnswer() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(160)
        let session = try await harness.service.removeIdle(from: at(120), until: at(150))
        #expect(TimerRules.activeDuration(of: session, at: at(160)) == .hours(2) + .minutes(10))
        let (_, next) = try await harness.service.splitAtIdle(from: at(155), resumingAt: at(158))
        #expect(next.firstStartedAt == at(158))
    }

    @Test("Criterion 9: a split with under a minute before the idle time keeps no entry")
    func splitTooShort() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(150)
        let (committed, next) = try await harness.service.splitAtIdle(from: at(0.5))
        #expect(committed == nil)
        #expect(try await harness.entries().isEmpty)
        #expect(try await harness.stores.activeSession.load() == next)
    }

    @Test("Criterion 12: pauses added, moved and deleted on a running session are saved and change the clock")
    func editPauses() async throws {
        let harness = try await ServiceHarness()
        let started = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(60)
        func edit(removed: [Pause.ID] = [], changed: [Pause] = [], added: [DateInterval] = []) -> SessionEdit {
            SessionEdit(
                session: started.firstStartedAt, draft: SessionDraft(title: "Focus"), removedPauses: removed,
                changedPauses: changed, addedPauses: added)
        }
        let added = try await harness.service.apply(edit(added: [DateInterval(start: at(10), end: at(20))]))
        #expect(try await harness.stores.activeSession.load() == added)
        let pauseID = try #require(added.pauses.first?.id)
        let moved = try await harness.service.apply(
            edit(changed: [Pause(id: pauseID, startedAt: at(10), endedAt: at(30), kind: .manual)]))
        let stored = try #require(try await harness.stores.activeSession.load())
        #expect(stored == moved)
        #expect(TimerRules.activeDuration(of: stored, at: at(90)) == .minutes(70))
        _ = try await harness.service.apply(edit(removed: [pauseID]))
        let cleared = try #require(try await harness.stores.activeSession.load())
        #expect(TimerRules.activeDuration(of: cleared, at: at(90)) == .minutes(90))
    }

    @Test("Errors pass through typed")
    func errors() async throws {
        let harness = try await ServiceHarness()
        let service = harness.service
        await #expect(throws: TimerError.noActiveSession) { try await service.removeIdle(from: at(0)) }
        await #expect(throws: TimerError.noActiveSession) { try await service.splitAtIdle(from: at(0)) }
        let draft = SessionDraft(title: "Focus")
        await #expect(throws: TimerError.sessionChanged) {
            try await service.apply(SessionEdit(session: at(0), draft: draft, removedPauses: [UUID()]))
        }
        let started = try await service.start(draft).firstStartedAt
        harness.clock.now = at(60)
        await #expect(throws: TimerError.pauseNotFound) {
            try await service.apply(SessionEdit(session: started, draft: draft, removedPauses: [UUID()]))
        }
        await #expect(throws: TimerError.pauseNotFound) {
            let unknown = Pause(startedAt: at(1), endedAt: at(2))
            return try await service.apply(SessionEdit(session: started, draft: draft, changedPauses: [unknown]))
        }
        await #expect(throws: TimerError.invalidPause(.pauseOutsideSpan)) {
            try await service.apply(
                SessionEdit(session: started, draft: draft, addedPauses: [DateInterval(start: at(50), end: at(70))]))
        }
        _ = try await service.pause()
        await #expect(throws: TimerError.notRunning) { try await service.removeIdle(from: at(30)) }
        await #expect(throws: TimerError.notRunning) { try await service.splitAtIdle(from: at(30)) }
    }
}
