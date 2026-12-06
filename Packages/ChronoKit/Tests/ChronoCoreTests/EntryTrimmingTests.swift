import ChronoCore
import Foundation
import Testing

@Suite("Entries never overlap: the saved one wins (spec timeline D7, 2026-12-06)")
struct EntryTrimmingTests {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)
    private let newID = UUID()

    private func at(_ minute: Int) -> Date { base.addingTimeInterval(Double(minute) * 60) }

    private func entry(
        _ title: String, _ from: Int, _ to: Int, pauses: [Pause] = [], tags: [UUID] = [], notes: String? = nil
    ) -> TimeEntry {
        let paused = pauses.totalDuration
        return TimeEntry(
            title: title, startedAt: at(from), endedAt: at(to), activeDuration: .minutes(to - from) - paused,
            notes: notes, tagIDs: tags, pauses: pauses)
    }

    private func plan(_ new: TimeEntry, among others: [TimeEntry]) -> EntryTrimPlan {
        EntryTrimming.plan(placing: new, among: others, makeID: { newID })
    }

    @Test("Entries that only touch, or lie apart, are left alone")
    func untouched() {
        let new = entry("New", 60, 120)
        #expect(plan(new, among: [entry("Before", 0, 60), entry("After", 120, 180), entry("Far", 300, 400)]).isEmpty)
    }

    @Test("An entry sticking out at the start or the end is cut back to the edge")
    func partial() throws {
        let new = entry("New", 60, 120)
        let result = plan(new, among: [entry("Early", 30, 90), entry("Late", 100, 150)])

        let early = try #require(result.updates.first { $0.title == "Early" })
        let late = try #require(result.updates.first { $0.title == "Late" })
        #expect((early.startedAt, early.endedAt, early.activeDuration) == (at(30), at(60), .minutes(30)))
        #expect((late.startedAt, late.endedAt, late.activeDuration) == (at(120), at(150), .minutes(30)))
        #expect(result.inserts.isEmpty && result.deletes.isEmpty)
    }

    @Test("An entry the new one covers is deleted, whatever its length")
    func covered() {
        let new = entry("New", 60, 120)
        let inside = entry("Inside", 70, 80)
        let same = entry("Same", 60, 120)
        let result = plan(new, among: [inside, same])
        #expect(Set(result.deletes) == [inside.id, same.id])
        #expect(result.updates.isEmpty && result.inserts.isEmpty)
    }

    @Test("An entry around the new one is split; the later part is new, with the same title, notes and tags")
    func split() throws {
        let tag = UUID()
        let pause = Pause(startedAt: at(40), endedAt: at(50))
        let crossing = Pause(startedAt: at(110), endedAt: at(130))
        let outer = entry("Outer", 0, 180, pauses: [pause, crossing], tags: [tag], notes: "n")
        let result = plan(entry("New", 60, 120), among: [outer])

        let first = try #require(result.updates.first)
        let second = try #require(result.inserts.first)
        #expect(first.id == outer.id)
        #expect((first.startedAt, first.endedAt) == (at(0), at(60)))
        #expect(first.pauses == [pause])
        #expect(first.activeDuration == .minutes(50))
        #expect(second.id == newID)
        #expect((second.startedAt, second.endedAt) == (at(120), at(180)))
        #expect((second.title, second.notes, second.tagIDs) == ("Outer", "n", [tag]))
        #expect(second.pauses.map { [$0.startedAt, $0.endedAt] } == [[at(120), at(130)]])
        #expect(second.pauses.first?.id != crossing.id)
        #expect(second.activeDuration == .minutes(50))
        #expect(result.deletes.isEmpty)
        #expect(try first.validated() == first)
        #expect(try second.validated() == second)
    }

    @Test("What is left of a pause that the cut runs through stays a valid entry")
    func clippedPause() throws {
        let pause = Pause(startedAt: at(50), endedAt: at(70))
        let result = plan(entry("New", 60, 120), among: [entry("Early", 30, 90, pauses: [pause])])

        let early = try #require(result.updates.first)
        #expect(early.pauses.map { [$0.startedAt, $0.endedAt] } == [[at(50), at(60)]])
        #expect(early.activeDuration == .minutes(20))
        #expect(try early.validated() == early)
    }

    @Test("A remainder with no active time worth keeping is dropped, and a split keeps the part that is left")
    func tooLittleLeft() {
        let paused = Pause(startedAt: at(0), endedAt: at(60))
        let result = plan(entry("New", 60, 120), among: [entry("Paused", 0, 90, pauses: [paused])])
        #expect(result.deletes.count == 1 && result.updates.isEmpty)

        let tail = Pause(startedAt: at(120), endedAt: at(180))
        let outer = entry("Outer", 0, 180, pauses: [tail])
        let split = plan(entry("New", 60, 120), among: [outer])
        #expect(split.updates.map(\.id) == [outer.id])
        #expect(split.inserts.isEmpty)
    }

    @Test("The entry being saved is never its own neighbour")
    func itself() {
        let existing = entry("Same", 60, 120)
        #expect(plan(existing, among: [existing]).isEmpty)
    }
}
