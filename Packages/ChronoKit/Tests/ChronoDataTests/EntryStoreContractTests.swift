import ChronoCore
import Foundation
import Testing

@Suite("EntryStore contract", .timeLimit(.minutes(1)))
struct EntryStoreContractTests {
    @Test("An inserted entry reads back unchanged, tags in order", arguments: StoreKind.allCases)
    func insertedEntryReadsBack(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("a", "b", "c")
        var entry = makeEntry(tags: [tags[2], tags[0], tags[1]])
        entry.notes = "Fixed memory leak in batch emitter"
        entry.activeDuration = .seconds(3_000)  // paused for 10 minutes

        try await stores.entries.insert(entry)

        let stored = try await stores.entries.entry(id: entry.id)
        #expect(stored == entry)
        #expect(stored?.tagIDs == [tags[2].id, tags[0].id, tags[1].id])
    }

    @Test("A missing entry reads back as nil", arguments: StoreKind.allCases)
    func missingEntryIsNil(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        #expect(try await stores.entries.entry(id: UUID()) == nil)
    }

    @Test("Entries are stored normalized (trimmed title)", arguments: StoreKind.allCases)
    func entriesAreStoredNormalized(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let entry = makeEntry("  Code review  ")
        try await stores.entries.insert(entry)

        #expect(try await stores.entries.entry(id: entry.id)?.title == "Code review")
    }

    @Test("Overlap query: crossing, containing and inside count; touching does not", arguments: StoreKind.allCases)
    func overlapQuery(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        // Query window: 10:00–12:00 (offsets 3_600–10_800 from 09:00).
        let window = interval(from: 3_600, length: 7_200)
        let crossesStart = makeEntry("crosses start", at: 1_800, length: 3_600)  // 09:30–10:30
        let inside = makeEntry("inside", at: 5_400, length: 1_800)  // 10:30–11:00
        let crossesEnd = makeEntry("crosses end", at: 9_000, length: 3_600)  // 11:30–12:30
        let contains = makeEntry("contains", at: 0, length: 14_400)  // 09:00–13:00
        let endsAtStart = makeEntry("ends at start", at: 0, length: 3_600)  // 09:00–10:00
        let startsAtEnd = makeEntry("starts at end", at: 10_800, length: 600)  // 12:00–12:10
        let farAway = makeEntry("far away", at: 86_400, length: 600)
        for entry in [inside, startsAtEnd, crossesEnd, farAway, contains, endsAtStart, crossesStart] {
            try await stores.entries.insert(entry)
        }

        let found = try await stores.entries.entries(overlapping: window)

        #expect(found.map(\.title) == ["contains", "crosses start", "inside", "crosses end"])
    }

    @Test("Entries starting at the same time are ordered by id, the same in every store", arguments: StoreKind.allCases)
    func equalStartTimesHaveStableOrder(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let entries = (0..<5).map { makeEntry("same start \($0)") }
        for entry in entries { try await stores.entries.insert(entry) }

        let found = try await stores.entries.entries(overlapping: interval(from: 0, length: 60))

        #expect(found.map(\.id) == entries.map(\.id).sorted { $0.uuidString < $1.uuidString })
    }

    @Test("Update replaces every field, including tags and their order", arguments: StoreKind.allCases)
    func updateReplacesFields(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("a", "b", "c")
        var entry = makeEntry(tags: [tags[0], tags[1]])
        try await stores.entries.insert(entry)
        entry.title = "Renamed"
        entry.startedAt = entry.startedAt.addingTimeInterval(-600)
        entry.activeDuration = .seconds(1_200)
        entry.notes = "now with notes"
        entry.tagIDs = [tags[2].id, tags[0].id]

        try await stores.entries.update(entry)

        #expect(try await stores.entries.entry(id: entry.id) == entry)
    }

    @Test("Updating or deleting a missing entry throws notFound", arguments: StoreKind.allCases)
    func missingEntryThrowsNotFound(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        await #expect(throws: PersistenceError.notFound) { try await stores.entries.update(makeEntry()) }
        await #expect(throws: PersistenceError.notFound) { try await stores.entries.delete(id: UUID()) }
    }

    @Test("Delete removes the entry", arguments: StoreKind.allCases)
    func deleteRemovesEntry(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("a")
        let (keep, remove) = (makeEntry("keep", tags: tags), makeEntry("remove", at: 7_200, tags: tags))
        try await stores.entries.insert(keep)
        try await stores.entries.insert(remove)

        try await stores.entries.delete(id: remove.id)

        #expect(try await stores.entries.entry(id: remove.id) == nil)
        #expect(try await stores.entries.entries(overlapping: interval(from: 0, length: 86_400)) == [keep])
    }

    @Test("An unknown tag is rejected and nothing is written", arguments: StoreKind.allCases)
    func unknownTagIsRejected(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let known = try await stores.makeTags("known")
        let ghost = UUID()
        var entry = makeEntry(tags: known)
        entry.tagIDs.append(ghost)

        await #expect(throws: PersistenceError.unknownTag(ghost)) { try await stores.entries.insert(entry) }
        #expect(try await stores.entries.entry(id: entry.id) == nil)
    }

    @Test("An invalid entry is rejected with the reason and nothing is written", arguments: StoreKind.allCases)
    func invalidEntryIsRejected(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        var entry = makeEntry(length: 60)
        entry.activeDuration = .seconds(61)

        await #expect(throws: PersistenceError.invalidEntry(.activeDurationExceedsSpan)) {
            try await stores.entries.insert(entry)
        }
        #expect(try await stores.entries.entry(id: entry.id) == nil)
    }

    @Test("Deleting a tag removes it from entries but keeps the entries", arguments: StoreKind.allCases)
    func deletingTagKeepsEntries(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("a", "b", "c")
        let entry = makeEntry(tags: tags)
        try await stores.entries.insert(entry)

        try await stores.tags.delete(id: tags[1].id)

        #expect(try await stores.entries.entry(id: entry.id)?.tagIDs == [tags[0].id, tags[2].id])
    }
}

@Suite("EntryStore totals and observation", .timeLimit(.minutes(1)))
struct EntryStoreTotalsAndObservationTests {
    @Test("Tag totals sum active time per tag, all time and within an interval", arguments: StoreKind.allCases)
    func tagTotals(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("deepwork", "interface", "unused")
        let (deep, ui) = (tags[0], tags[1])
        var paused = makeEntry("paused", at: 0, length: 3_600, tags: [deep])
        paused.activeDuration = .seconds(3_000)
        let entries = [
            paused,  // deep 3000
            makeEntry("both", at: 7_200, length: 1_800, tags: [ui, deep]),  // deep+ui 1800
            makeEntry("ui", at: 86_400, length: 600, tags: [ui]),  // ui 600, next day
            makeEntry("untagged", at: 90_000, length: 900),
        ]
        for entry in entries { try await stores.entries.insert(entry) }

        let allTime = try await stores.entries.totals(startingIn: nil)
        #expect(allTime.byTag.mapValues(\.activeDuration) == [deep.id: .seconds(4_800), ui.id: .seconds(2_400)])
        #expect(allTime.byTag.mapValues(\.entryCount) == [deep.id: 2, ui.id: 2])
        #expect(allTime.overall == EntryTotals(entryCount: 4, activeDuration: .seconds(6_300)))

        let firstDay = try await stores.entries.totals(startingIn: interval(from: 0, length: 86_400))
        #expect(firstDay.byTag.mapValues(\.activeDuration) == [deep.id: .seconds(4_800), ui.id: .seconds(1_800)])
        #expect(firstDay.overall == EntryTotals(entryCount: 2, activeDuration: .seconds(4_800)))
    }

    @Test("An entry counts toward the interval it starts in, not one it only overlaps", arguments: StoreKind.allCases)
    func totalsCountByStart(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("deepwork")
        // 23:00 on day 0 to 01:00 on day 1 (spec tags D4).
        try await stores.entries.insert(makeEntry("late", at: 82_800, length: 7_200, tags: tags))

        let dayZero = try await stores.entries.totals(startingIn: interval(from: 0, length: 86_400))
        let dayOne = try await stores.entries.totals(startingIn: interval(from: 86_400, length: 86_400))
        #expect(dayZero.overall == EntryTotals(entryCount: 1, activeDuration: .seconds(7_200)))
        #expect(dayZero.byTag[tags[0].id]?.entryCount == 1)
        #expect(dayOne.overall == EntryTotals(entryCount: 0, activeDuration: .zero))
        #expect(dayOne.byTag.isEmpty)

        let fromStart = try await stores.entries.totals(startingIn: interval(from: 82_800, length: 1))
        #expect(fromStart.overall.entryCount == 1)  // the start is inclusive, the end exclusive
        let endingAtStart = try await stores.entries.totals(startingIn: interval(from: 0, length: 82_800))
        #expect(endingAtStart.overall.entryCount == 0)
    }

    @Test("Totals observation emits at once, then after an insert, update and delete", arguments: StoreKind.allCases)
    func totalsObservation(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("deepwork")
        var updates = stores.entries.observeTotals(startingIn: nil).makeAsyncIterator()
        #expect(try await nextValue(of: &updates)?.overall.entryCount == 0)

        var entry = makeEntry(tags: tags)
        try await stores.entries.insert(entry)
        #expect(try await nextValue(of: &updates)?.byTag[tags[0].id]?.activeDuration == .seconds(3_600))

        entry.activeDuration = .seconds(1_800)
        try await stores.entries.update(entry)
        #expect(try await nextValue(of: &updates)?.overall.activeDuration == .seconds(1_800))

        try await stores.entries.delete(id: entry.id)
        #expect(try await nextValue(of: &updates)?.overall == EntryTotals(entryCount: 0, activeDuration: .zero))
    }

    @Test("No entries means empty totals", arguments: StoreKind.allCases)
    func emptyTotals(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        try await stores.makeTags("lonely")
        #expect(try await stores.entries.totals(startingIn: nil).byTag.isEmpty)
    }

    @Test("Observation emits current entries, then after inserts and updates", arguments: StoreKind.allCases)
    func observationEmitsChanges(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let window = interval(from: 0, length: 86_400)
        var first = makeEntry("first")
        try await stores.entries.insert(first)
        var iterator = stores.entries.observeEntries(overlapping: window).makeAsyncIterator()

        #expect(try await nextValue(of: &iterator) == [first])

        let second = makeEntry("second", at: 7_200)
        try await stores.entries.insert(second)
        #expect(try await nextValue(of: &iterator) == [first, second])

        first.title = "first, renamed"
        try await stores.entries.update(first)
        #expect(try await nextValue(of: &iterator) == [first, second])
    }

    @Test("Changes outside the observed interval don't emit", arguments: StoreKind.allCases)
    func changesOutsideIntervalDontEmit(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let window = interval(from: 0, length: 3_600)
        var iterator = stores.entries.observeEntries(overlapping: window).makeAsyncIterator()
        #expect(try await nextValue(of: &iterator) == [])

        try await stores.entries.insert(makeEntry("tomorrow", at: 86_400))
        let inside = makeEntry("inside", at: 600, length: 600)
        try await stores.entries.insert(inside)

        #expect(try await nextValue(of: &iterator) == [inside])
    }

    @Test("Cancelling the consuming task ends the observation", arguments: StoreKind.allCases)
    func cancellingEndsObservation(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let stream = stores.entries.observeEntries(overlapping: interval(from: 0, length: 86_400))
        let received = Received()
        let consumer = Task {
            for try await value in stream { await received.append(value.count) }
        }
        try await waitUntil { await received.values.count == 1 }

        consumer.cancel()
        _ = await consumer.result  // returns only once iteration has stopped

        // The consumer has finished, so a value now would have nowhere to go; no wait is needed to see that.
        try await stores.entries.insert(makeEntry())
        #expect(await received.values == [0])
    }
}

/// Collects values from a concurrently running consumer.
private actor Received {
    private(set) var values: [Int] = []
    func append(_ value: Int) { values.append(value) }
}

/// Polls `condition` every 10 ms for up to `limit`: a guard against a hang, not a latency check (that is `nextValue`'s).
private func waitUntil(
    _ limit: Duration = .seconds(10), _ condition: @Sendable () async -> Bool
) async throws {
    let deadline = ContinuousClock.now + limit
    while await !condition() {
        guard ContinuousClock.now < deadline else {
            Issue.record("condition not met within \(limit)")
            return
        }
        try await Task.sleep(for: .milliseconds(10))
    }
}
