import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

/// The session editor's start field (spec session-start-edit D6, D7).
@MainActor
@Suite("Session editor: the start", .timeLimit(.minutes(1)))
struct SessionStartEditorTests {
    private func running(at now: Date = december(7, 12)) async throws -> (TrackerHarness, EntryEditorViewModel) {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 9)
        await harness.controls.start()
        harness.time.now = now
        harness.model.edit(.session(try #require(harness.controls.session)))
        return (harness, try #require(harness.model.editor))
    }

    @Test("The start can be changed on a session, the end can't")
    func startEditable() async throws {
        let (_, editor) = try await running()
        #expect(!editor.canEditTimes)
        editor.startedAt = december(7, 8, 30)
        #expect(editor.problem == nil)
        #expect(editor.activeDuration == .minutes(210))
    }

    @Test("Save moves the start; the session keeps running under its new start")
    func saveMoves() async throws {
        let (harness, editor) = try await running()
        editor.startedAt = december(7, 8, 30)
        #expect(await editor.save())
        let stored = try #require(try await harness.timerHarness.session)
        #expect(stored.firstStartedAt == december(7, 8, 30))
    }

    @Test("A start in the future is refused with the reason")
    func future() async throws {
        let (_, editor) = try await running()
        editor.startedAt = december(7, 13)
        #expect(editor.problem == "The start can't be in the future.")
        #expect(!editor.canSave)
    }

    @Test("A paused session needs a start before the open pause")
    func paused() async throws {
        let (harness, _) = try await running()
        await harness.controls.toggle()
        let paused = try #require(harness.controls.session)
        harness.model.edit(.session(paused))
        let editor = try #require(harness.model.editor)
        editor.startedAt = december(7, 12)
        #expect(editor.problem == "The start must be before the pause that is open.")
        editor.startedAt = december(7, 8)
        #expect(editor.problem == nil)
    }

    @Test("A later start clips the pause it passes, and the active time follows")
    func laterClips() async throws {
        let (_, editor) = try await running()
        editor.pauses = [Pause(startedAt: december(7, 9, 30), endedAt: december(7, 10), kind: .manual)]
        editor.startedAt = december(7, 9, 45)
        #expect(editor.problem == nil)
        #expect(editor.activeDuration == .minutes(135 - 15))
    }

    @Test("Moving earlier over committed entries counts them; moving back clears the warning")
    func overlapWarning() async throws {
        let (harness, editor) = try await running()
        for hour in [6, 7] {
            try await harness.stores.entries.insert(
                ManualEntry.entry(
                    title: "Old", startedAt: december(7, hour), endedAt: december(7, hour, 50), tagIDs: [], notes: nil))
        }
        await editor.refreshOverlap()
        #expect(editor.overlapCount == 0)

        editor.startedAt = december(7, 6, 30)
        await editor.refreshOverlap()
        #expect(editor.overlapCount == 2)
        #expect(editor.overlapFirst?.startedAt == december(7, 6), "the warning can name the earliest one")

        editor.startedAt = december(7, 9)
        await editor.refreshOverlap()
        #expect(editor.overlapCount == 0)
        #expect(editor.overlapFirst == nil)
    }

    @Test("Save with a new start and a new pause applies both")
    func startAndPause() async throws {
        let (harness, editor) = try await running()
        editor.startedAt = december(7, 8)
        editor.addPause()
        #expect(await editor.save())
        let stored = try #require(try await harness.timerHarness.session)
        #expect(stored.firstStartedAt == december(7, 8))
        #expect(stored.pauses.count == 1)
    }
}
