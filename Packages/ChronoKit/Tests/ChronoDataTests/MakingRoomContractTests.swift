import ChronoCore
import Foundation
import Testing

/// Saving an entry cuts back, splits or deletes the entries it overlaps, in one transaction, on both stores
/// (spec timeline D7, revision 2026-12-06).
@Suite("Entries make room contract", .timeLimit(.minutes(1)))
struct MakingRoomContractTests {
    /// Minutes from 09:00 (the reference time), as the `at` and `length` of `makeEntry`.
    private func entry(_ title: String, _ from: Int, _ to: Int, tags: [Tag] = []) -> TimeEntry {
        makeEntry(title, at: TimeInterval(from * 60), length: TimeInterval((to - from) * 60), tags: tags)
    }

    private func titlesAndSpans(_ stores: TestStores) async throws -> [String] {
        let all = DateInterval(start: .distantPast, end: .distantFuture)
        return try await stores.entries.entries(overlapping: all).map {
            let start = Int($0.startedAt.timeIntervalSince(.testReference) / 60)
            let end = Int($0.endedAt.timeIntervalSince(.testReference) / 60)
            return "\($0.title) \(start)–\(end)"
        }
    }

    @Test(
        "Insert cuts back both neighbours, deletes a covered one and splits a surrounding one",
        arguments: StoreKind.allCases)
    func insert(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("deep")
        for existing in [
            entry("Early", 0, 70), entry("Inside", 80, 90), entry("Late", 110, 200),
            entry("Around", 300, 600, tags: tags),
        ] {
            try await stores.entries.insert(existing)
        }

        let plan = try await stores.entries.insertMakingRoom(entry("New", 60, 120))
        #expect(plan.affectedCount == 3 && plan.inserts.isEmpty)
        #expect(try await titlesAndSpans(stores) == ["Early 0–60", "New 60–120", "Late 120–200", "Around 300–600"])

        let split = try await stores.entries.insertMakingRoom(entry("Middle", 400, 450))
        #expect(split.inserts.count == 1)
        #expect(
            try await titlesAndSpans(stores)
                == [
                    "Early 0–60", "New 60–120", "Late 120–200", "Around 300–400", "Middle 400–450", "Around 450–600",
                ])
        let later = try #require(split.inserts.first)
        #expect(try await stores.entries.entry(id: later.id)?.tagIDs == tags.map(\.id))
    }

    @Test("Update makes room for the moved entry, and leaves the entry itself in place", arguments: StoreKind.allCases)
    func update(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let moving = entry("Moving", 0, 30)
        try await stores.entries.insert(moving)
        try await stores.entries.insert(entry("Other", 60, 120))

        var moved = moving
        moved.startedAt = Date.testReference.addingTimeInterval(90 * 60)
        moved.endedAt = Date.testReference.addingTimeInterval(150 * 60)
        moved.activeDuration = .minutes(60)
        try await stores.entries.updateMakingRoom(moved)

        #expect(try await titlesAndSpans(stores) == ["Other 60–90", "Moving 90–150"])
    }

    @Test("A failed save leaves the neighbours as they were", arguments: StoreKind.allCases)
    func failureChangesNothing(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let neighbour = entry("Neighbour", 0, 120)
        try await stores.entries.insert(neighbour)
        let unknown = Tag(name: "unknown", colorHex: "#ff6b35", sortOrder: 0)

        await #expect(throws: PersistenceError.unknownTag(unknown.id)) {
            try await stores.entries.insertMakingRoom(entry("New", 30, 60, tags: [unknown]))
        }
        await #expect(throws: PersistenceError.notFound) {
            try await stores.entries.updateMakingRoom(entry("Nobody", 30, 60))
        }

        #expect(try await stores.entries.entry(id: neighbour.id) == neighbour)
        #expect(try await titlesAndSpans(stores) == ["Neighbour 0–120"])
    }

    @Test("Stopping a timer makes room for its entry, with or without a next session", arguments: StoreKind.allCases)
    func commit(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        try await stores.entries.insert(entry("Before", 0, 60))
        try await stores.entries.insert(entry("Cover", 70, 80))
        try await stores.activeSession.save(makeSession())

        try await stores.activeSession.commit(entry("Timer", 30, 90))
        #expect(try await titlesAndSpans(stores) == ["Before 0–30", "Timer 30–90"])

        try await stores.activeSession.save(makeSession())
        try await stores.entries.insert(entry("Later", 100, 200))
        let next = ActiveSession(title: "Next", firstStartedAt: Date.testReference.addingTimeInterval(7_200))
        try await stores.activeSession.commit(entry("Second", 150, 210), thenStart: next)
        #expect(try await titlesAndSpans(stores) == ["Before 0–30", "Timer 30–90", "Later 100–150", "Second 150–210"])
    }
}
