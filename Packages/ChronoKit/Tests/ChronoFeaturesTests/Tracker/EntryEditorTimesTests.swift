import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

/// The editor's one date and two times (spec tracker D14b).
@MainActor
@Suite("Entry editor: date and times", .timeLimit(.minutes(1)))
struct EntryEditorTimesTests {
    /// A new entry opened at 14:40 on Monday 7 December: 14:10–14:40.
    private func newEntry() async throws -> EntryEditorViewModel {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 14, 40)
        harness.model.presentNewEntry()
        return try #require(harness.model.editor)
    }

    @Test("The date moves start, end and pauses by whole days, keeping their times")
    func dateMovesEverything() async throws {
        let editor = try await newEntry()
        editor.addPause()
        let pause = try #require(editor.pauses.first)
        editor.day = december(3, 8)
        #expect((editor.startedAt, editor.endedAt) == (december(3, 14, 10), december(3, 14, 40)))
        let moved = try #require(editor.pauses.first)
        #expect(moved.startedAt == scheduleCalendar.date(byAdding: .day, value: -4, to: pause.startedAt))
        #expect(editor.problem == nil)
    }

    @Test("An end time after the start stays on the start's day; an earlier one is the next day")
    func endTime() async throws {
        let editor = try await newEntry()
        editor.day = december(3)
        editor.endTime = december(1, 16, 5)
        #expect(editor.endedAt == december(3, 16, 5))
        #expect(!editor.endsNextDay)
        editor.startedAt = december(3, 22)
        editor.endTime = december(1, 1, 30)
        #expect(editor.endedAt == december(4, 1, 30))
        #expect(editor.endsNextDay)
        #expect(editor.showsEndAsTime)
    }

    @Test("An entry of a day or more shows its end with the date")
    func longEntry() async throws {
        let editor = try await newEntry()
        editor.startedAt = december(5, 9)
        #expect(!editor.showsEndAsTime)
    }
}
