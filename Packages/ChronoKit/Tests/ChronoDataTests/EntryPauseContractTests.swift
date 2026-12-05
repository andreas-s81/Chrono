import ChronoCore
import Foundation
import Testing

/// 10:00–12:00 after `.testReference` (09:00), paused 10:30–10:45 and 11:00–11:20: 1h 25m active (spec timer-core
/// criterion 2), plus an idle pause when asked.
private func pausedEntry(withIdle: Bool = false) -> TimeEntry {
    func at(_ minutes: Double) -> Date { Date.testReference.addingTimeInterval(minutes * 60) }
    var pauses = [
        Pause(startedAt: at(90), endedAt: at(105), kind: .manual),
        Pause(startedAt: at(120), endedAt: at(140), kind: .manual),
    ]
    if withIdle {
        pauses.append(Pause(startedAt: at(170.5), endedAt: at(175.25), kind: .idle))
    }
    let active: Duration = withIdle ? .seconds(85 * 60 - 285) : .seconds(85 * 60)
    return TimeEntry(
        title: "Focus", startedAt: at(60), endedAt: at(180), activeDuration: active, pauses: pauses)
}

@Suite("EntryStore contract: pauses", .timeLimit(.minutes(1)))
struct EntryPauseContractTests {
    @Test("An entry's pauses round-trip exactly: order, kind, id and milliseconds", arguments: StoreKind.allCases)
    func pausesRoundTrip(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let entry = pausedEntry(withIdle: true)
        try await stores.entries.insert(entry)

        let byID = try await stores.entries.entry(id: entry.id)
        let byInterval = try await stores.entries.entries(overlapping: interval(from: 0, length: 86_400))
        #expect(byID == entry)
        #expect(byInterval == [entry])
        #expect(byID?.pauses.map(\.kind) == [.manual, .manual, .idle])
    }

    @Test("Criterion 2's entry reads back with two pauses and 1h 25m", arguments: StoreKind.allCases)
    func criterionTwo(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let entry = pausedEntry()
        try await stores.entries.insert(entry)

        let stored = try #require(try await stores.entries.entry(id: entry.id))
        #expect(stored.pauses.count == 2)
        #expect(stored.activeDuration == .seconds(85 * 60))
        #expect(stored.span - stored.pauses.totalDuration == .seconds(85 * 60))
    }

    @Test("Pauses given out of order are stored sorted", arguments: StoreKind.allCases)
    func storedSorted(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        var entry = pausedEntry()
        let sorted = entry.pauses
        entry.pauses.reverse()
        try await stores.entries.insert(entry)

        #expect(try await stores.entries.entry(id: entry.id)?.pauses == sorted)
    }

    @Test("Update replaces pauses: added, moved and removed, ids kept", arguments: StoreKind.allCases)
    func updateReplacesPauses(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        var entry = pausedEntry()
        try await stores.entries.insert(entry)

        let kept = entry.pauses[0]
        var moved = entry.pauses[1]
        moved.startedAt = moved.startedAt.addingTimeInterval(600)
        let added = Pause(
            startedAt: Date.testReference.addingTimeInterval(170 * 60),
            endedAt: Date.testReference.addingTimeInterval(175 * 60), kind: .manual)
        entry.pauses = [added, moved]
        entry.activeDuration = .seconds(60 * 60)
        try await stores.entries.update(entry)

        let stored = try await stores.entries.entry(id: entry.id)
        #expect(stored?.pauses == [moved, added])
        #expect(stored?.pauses.contains { $0.id == kept.id } == false)
    }

    @Test("Deleting an entry deletes its pauses", arguments: StoreKind.allCases)
    func deleteRemovesPauses(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        var entry = pausedEntry()
        try await stores.entries.insert(entry)
        try await stores.entries.delete(id: entry.id)

        entry.pauses = []
        try await stores.entries.insert(entry)
        #expect(try await stores.entries.entry(id: entry.id)?.pauses == [])
    }

    @Test("Overlapping pauses are rejected with the reason and nothing is written", arguments: StoreKind.allCases)
    func invalidPausesRejected(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        var entry = pausedEntry()
        entry.pauses[1].startedAt = entry.pauses[0].startedAt.addingTimeInterval(60)

        await #expect(throws: PersistenceError.invalidEntry(.pausesOverlap)) {
            try await stores.entries.insert(entry)
        }
        #expect(try await stores.entries.entry(id: entry.id) == nil)
    }
}
