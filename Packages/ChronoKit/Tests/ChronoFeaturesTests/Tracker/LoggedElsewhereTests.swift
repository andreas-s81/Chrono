import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

/// An entry logged from a session that began on an earlier day isn't in today's log (tracker D1), so the screen says
/// where it went.
@MainActor
@Suite("Logging an entry that starts on another day", .timeLimit(.minutes(1)))
struct LoggedElsewhereTests {
    private func logged(startedAt: Date) async throws -> TrackerHarness {
        let harness = try await TrackerHarness()
        let running = Task { await harness.controls.run() }
        defer { running.cancel() }
        harness.time.now = december(7, 9)
        await harness.controls.start()
        harness.time.now = december(7, 9, 20)
        if startedAt != december(7, 9) {
            harness.model.edit(.session(try #require(harness.controls.session)))
            try #require(harness.model.editor).startedAt = startedAt
            #expect(await harness.model.editor?.save() == true)
            harness.model.editor = nil
            await eventually { harness.controls.session?.firstStartedAt == startedAt }
        }
        await harness.controls.requestLog()
        // A long session asks about lunch first.
        if let question = harness.controls.question { await harness.controls.answer(.keepFullTime, to: question) }
        return harness
    }

    @Test("A session moved to yesterday is logged there, and the screen says so until dismissed")
    func yesterday() async throws {
        let harness = try await logged(startedAt: december(6, 18))
        #expect(harness.controls.session == nil)
        let entry = try #require(harness.model.loggedElsewhere)
        #expect(entry.startedAt == december(6, 18))
        #expect(try await harness.timerHarness.entries.count == 1)

        harness.controls.lastLogged = nil
        #expect(harness.model.loggedElsewhere == nil)
    }

    @Test("An entry that starts today needs no notice")
    func today() async throws {
        let harness = try await logged(startedAt: december(7, 9))
        #expect(harness.controls.lastLogged != nil)
        #expect(harness.model.loggedElsewhere == nil)
    }

    @Test("Starting the next session clears it")
    func nextSession() async throws {
        let harness = try await logged(startedAt: december(6, 18))
        #expect(harness.model.loggedElsewhere != nil)
        await harness.controls.start()
        #expect(harness.controls.lastLogged == nil)
    }

    @Test("The session being edited is not one of the entries it overlaps: with none committed the count stays 0")
    func sessionDoesNotOverlapItself() async throws {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 9)
        await harness.controls.start()
        harness.time.now = december(7, 9, 20)
        harness.model.edit(.session(try #require(harness.controls.session)))
        let editor = try #require(harness.model.editor)
        editor.startedAt = december(6, 8)
        await editor.refreshOverlap()
        #expect(editor.overlapCount == 0)
        await harness.controls.refreshOverlap()
        #expect(harness.controls.overlapCount == 0)
    }
}
