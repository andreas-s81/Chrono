import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

/// Spec tracker D15a: no entry is saved over the running session's span, and ⌘N starts before the session.
@MainActor
@Suite("Entries over the running session (spec tracker D15a)", .timeLimit(.minutes(1)))
struct RunningSessionRefusalTests {
    /// A session started at 14:00 with the clock at 14:40.
    private func running() async throws -> TrackerHarness {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 14)
        await harness.controls.start()
        harness.time.now = december(7, 14, 40)
        return harness
    }

    private let refusal = "A timer is running over this time. Log it or stop it first."

    @Test("⌘N while a session runs opens 13:30–14:00, before the session")
    func defaultBeforeSession() async throws {
        let harness = try await running()
        harness.model.presentNewEntry()
        let editor = try #require(harness.model.editor)
        #expect((editor.startedAt, editor.endedAt) == (december(7, 13, 30), december(7, 14)))
        #expect(editor.problem == nil)
    }

    @Test("A session that began just after midnight leaves no room: the usual default opens, with the refusal")
    func noRoom() async throws {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 0, 2)
        await harness.controls.start()
        harness.time.now = december(7, 14, 40)
        harness.model.presentNewEntry()
        let editor = try #require(harness.model.editor)
        #expect(editor.endedAt == december(7, 14, 40))
        #expect(editor.problem == refusal)
        #expect(!editor.canSave)
    }

    @Test("A manual entry over the session is refused and nothing is stored; one before it is saved")
    func newEntry() async throws {
        let harness = try await running()
        harness.model.presentNewEntry()
        let editor = try #require(harness.model.editor)
        editor.startedAt = december(7, 13, 45)
        editor.endedAt = december(7, 14, 15)
        #expect(editor.problem == refusal)
        #expect(!(await editor.save()))
        #expect(try await harness.timerHarness.entries.isEmpty)

        editor.endedAt = december(7, 14)
        #expect(editor.problem == nil)
        #expect(await editor.save())
        #expect(try await harness.timerHarness.entries.count == 1)
    }

    @Test("A failed read of the session keeps the one the editor was given, so Save is still refused")
    func failedRead() async throws {
        let (stores, flaky) = InMemoryStores().withFlakySession()
        let time = ManualTimeSource(december(7, 14, 40))
        let session = ActiveSession(title: "", firstStartedAt: december(7, 14))
        try await stores.activeSession.save(session)
        flaky.failsLoads = true
        let editor = EntryEditorViewModel(
            mode: .newEntry,
            context: .init(
                stores: stores, timer: TimerService(activeSession: stores.activeSession, time: time), time: time,
                calendar: scheduleCalendar, session: session))
        await editor.load()
        editor.startedAt = december(7, 13, 45)
        editor.endedAt = december(7, 14, 15)

        #expect(editor.problem == refusal)
        #expect(!(await editor.save()))
        let everything = DateInterval(start: .distantPast, end: .distantFuture)
        #expect(try await stores.entries.entries(overlapping: everything).isEmpty)
    }

    @Test("A session that starts while the sheet is open is found when saving")
    func startedLater() async throws {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 14, 40)
        harness.model.presentNewEntry()
        let editor = try #require(harness.model.editor)
        editor.startedAt = december(7, 14, 10)
        editor.endedAt = december(7, 14, 30)
        #expect(editor.problem == nil)
        harness.time.now = december(7, 14, 20)  // the session starts in the middle of what is typed
        await harness.controls.start()
        harness.time.now = december(7, 14, 40)

        #expect(!(await editor.save()))
        #expect(editor.problem == refusal)
        #expect(try await harness.timerHarness.entries.isEmpty)
    }

    @Test("Editing an entry that already lies over the session is fine; moving it onto the session is not")
    func existingEntry() async throws {
        let harness = try await TrackerHarness()
        let old = ManualEntry.entry(
            title: "Old", startedAt: december(7, 14, 10), endedAt: december(7, 14, 30), tagIDs: [], notes: nil)
        try await harness.stores.entries.insert(old)
        harness.time.now = december(7, 14)
        await harness.controls.start()
        harness.time.now = december(7, 14, 40)

        harness.model.edit(.entry(old))
        let editor = try #require(harness.model.editor)
        editor.title = "Renamed"
        #expect(editor.problem == nil, "the times are as they were")
        #expect(await editor.save())

        let renamed = try #require(try await harness.stores.entries.entry(id: old.id))
        harness.model.editor = nil
        harness.model.edit(.entry(renamed))
        let mover = try #require(harness.model.editor)
        mover.startedAt = december(7, 13)
        mover.endedAt = december(7, 14, 30)
        #expect(mover.problem == refusal)
        mover.endedAt = december(7, 14)
        #expect(mover.problem == nil)
    }
}
