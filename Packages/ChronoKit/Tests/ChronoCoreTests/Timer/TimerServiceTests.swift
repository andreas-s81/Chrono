import ChronoCore
import Foundation
import Testing

@Suite("TimerService", .timeLimit(.minutes(1)))
struct TimerServiceTests {
    @Test("Start saves a running session with the draft before returning")
    func start() async throws {
        let harness = try await ServiceHarness()
        let started = try await harness.service.start(SessionDraft(title: "  Focus ", tagIDs: [harness.tag.id]))
        #expect(started.title == "Focus")
        #expect(try await harness.stores.activeSession.load() == started)
        #expect(started.firstStartedAt == at(0))
    }

    @Test("Pause, resume and toggle are saved; a repeated pause or resume writes nothing")
    func pauseResume() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(30)
        let paused = try await harness.service.pause()
        let writes = harness.sessions.writeCount
        #expect(try await harness.service.pause() == paused)
        #expect(harness.sessions.writeCount == writes)

        harness.clock.now = at(45)
        let resumed = try await harness.service.toggle()
        #expect(resumed.pauses.count == 1)
        #expect(try await harness.service.resume() == resumed)
        #expect(harness.sessions.writeCount == writes + 1)
        harness.clock.now = at(50)
        #expect(try await harness.service.toggle().isRunning == false)
        #expect(try await harness.stores.activeSession.load()?.pausedSince == at(50))
    }

    @Test("Every command needs a session")
    func noSession() async throws {
        let service = try await ServiceHarness().service
        await #expect(throws: TimerError.noActiveSession) { try await service.pause() }
        await #expect(throws: TimerError.noActiveSession) { try await service.resume() }
        await #expect(throws: TimerError.noActiveSession) { try await service.toggle() }
        await #expect(throws: TimerError.noActiveSession) { try await service.updateDraft(SessionDraft()) }
        await #expect(throws: TimerError.noActiveSession) { try await service.commit() }
        await #expect(throws: TimerError.noActiveSession) { try await service.discard() }
    }

    @Test("Update draft replaces title, tags and notes and keeps the timing")
    func updateDraft() async throws {
        let harness = try await ServiceHarness()
        let started = try await harness.service.start(SessionDraft(title: "Focus"))
        let updated = try await harness.service.updateDraft(
            SessionDraft(title: "Renamed", tagIDs: [harness.tag.id], notes: "n"))
        #expect(updated.title == "Renamed")
        #expect(updated.tagIDs == [harness.tag.id])
        #expect(updated.notes == "n")
        #expect(updated.firstStartedAt == started.firstStartedAt)
        #expect(try await harness.stores.activeSession.load() == updated)
    }

    @Test("Commit stores the entry, clears the session, and adds a lunch pause")
    func commit() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Focus"))
        harness.clock.now = at(360)
        let entry = try await harness.service.commit(lunch: Pause(startedAt: at(180), endedAt: at(225)))
        #expect(entry.activeDuration == .hours(5) + .minutes(15))
        #expect(entry.pauses.map(\.startedAt) == [at(180)])
        #expect(try await harness.entries() == [entry])
        #expect(try await harness.stores.activeSession.load() == nil)
    }

    @Test("Commit under a minute is refused and leaves the session; discard removes it")
    func tooShortAndDiscard() async throws {
        let harness = try await ServiceHarness()
        let started = try await harness.service.start(SessionDraft(title: "Oops"))
        harness.clock.now = at(0.5)
        await #expect(throws: TimerError.tooShort(minimum: .minutes(1))) { try await harness.service.commit() }
        #expect(try await harness.stores.activeSession.load() == started)
        try await harness.service.discard()
        #expect(try await harness.stores.activeSession.load() == nil)
        #expect(try await harness.entries().isEmpty)
    }

    @Test("Criterion 7: starting while a 45 min session runs commits it and starts the new one")
    func switchCommits() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "First"))
        harness.clock.now = at(45)
        let next = try await harness.service.start(SessionDraft(title: "Second"))
        let entries = try await harness.entries()
        #expect(entries.map(\.title) == ["First"])
        #expect(entries.map(\.activeDuration) == [.minutes(45)])
        #expect(try await harness.stores.activeSession.load() == next)
        #expect(next.isRunning)
    }

    @Test("Criterion 7: an unknown tag in the new draft changes nothing")
    func switchFailureChangesNothing() async throws {
        let harness = try await ServiceHarness()
        let first = try await harness.service.start(SessionDraft(title: "First"))
        harness.clock.now = at(45)
        let ghost = UUID()
        await #expect(throws: TimerError.persistence(.unknownTag(ghost))) {
            try await harness.service.start(SessionDraft(title: "Second", tagIDs: [ghost]))
        }
        #expect(try await harness.entries().isEmpty)
        #expect(try await harness.stores.activeSession.load() == first)
    }

    @Test("Criterion 7: a current session under a minute is discarded, not committed")
    func switchDiscardsShort() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Accident"))
        harness.clock.now = at(0.5)
        let next = try await harness.service.start(SessionDraft(title: "Real"))
        #expect(try await harness.entries().isEmpty)
        #expect(try await harness.stores.activeSession.load() == next)
    }

    @Test("Criterion 10: resuming an entry copies title and tags and switches like start")
    func resumeEntry() async throws {
        let harness = try await ServiceHarness()
        _ = try await harness.service.start(SessionDraft(title: "Old", tagIDs: [harness.tag.id], notes: "n"))
        harness.clock.now = at(30)
        let old = try await harness.service.commit()
        _ = try await harness.service.start(SessionDraft(title: "Other"))
        harness.clock.now = at(90)
        let resumed = try await harness.service.resume(entry: old)
        #expect(resumed == ActiveSession(title: "Old", firstStartedAt: at(90), tagIDs: [harness.tag.id]))
        #expect(try await harness.entries().map(\.title) == ["Old", "Other"])
    }
}
