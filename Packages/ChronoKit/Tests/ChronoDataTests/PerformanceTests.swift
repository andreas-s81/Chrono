import ChronoCore
import Foundation
import GRDB
import Testing

@testable import ChronoData

/// Spec persistence criterion 10 and tags criterion 10 (Debug build, this Mac): 10,000 entries over two years with
/// 50 tags.
@Suite("Performance", .serialized)
struct PerformanceTests {
    private static let entryCount = 10_000
    private static let days = 730
    private static let tagCount = 50

    /// A database filled with `entryCount` entries; returns it with the measured insert time.
    private func makeFilledDatabase() async throws -> (AppDatabase, Duration) {
        let database = try AppDatabase.inMemory()
        let time = FixedTimeSource(.testReference)
        let tagStore = GRDBTagStore(database: database, time: time)
        var tags: [Tag] = []
        for index in 0..<Self.tagCount {
            let tag = Tag(name: "tag\(index)", colorHex: "#ff6b35", sortOrder: index)
            try await tagStore.insert(tag)
            tags.append(tag)
        }
        let perDay = Double(Self.days * 86_400) / Double(Self.entryCount)
        let entries = (0..<Self.entryCount).map { index in
            makeEntry(
                "Entry \(index)", at: Double(index) * perDay, length: 1_800,
                tags: [tags[index % Self.tagCount], tags[(index + 3) % Self.tagCount]])
        }

        let started = ContinuousClock.now
        try await database.writer.write { db in
            for entry in entries { try GRDBEntryStore.insert(entry, at: .testReference, db) }
        }
        return (database, ContinuousClock.now - started)
    }

    @Test("10,000 entries insert in one transaction in under 3 s; queries meet their budgets")
    func meetsBudgets() async throws {
        let (database, insertTime) = try await makeFilledDatabase()
        let store = GRDBEntryStore(database: database, time: FixedTimeSource(.testReference))
        let oneYear = interval(from: 0, length: 365 * 86_400)

        _ = try await store.entries(overlapping: oneYear)  // warm-up: first query compiles statements
        let fetchStarted = ContinuousClock.now
        let yearEntries = try await store.entries(overlapping: oneYear)
        let fetchTime = ContinuousClock.now - fetchStarted

        let totalsStarted = ContinuousClock.now
        let totals = try await store.totals(startingIn: nil).byTag
        let totalsTime = ContinuousClock.now - totalsStarted

        print(
            "PERF insert 10k: \(insertTime), 1-year fetch (\(yearEntries.count) entries): \(fetchTime), tag totals: \(totalsTime)"
        )
        #expect(yearEntries.count == 5_000)
        #expect(totals.count == Self.tagCount)
        #expect(insertTime < .seconds(3))
        #expect(fetchTime < .milliseconds(150))
        #expect(totalsTime < .milliseconds(50))
    }

    @Test("Everything the tags screen reads first arrives well within the 100 ms it has (tags criterion 10)")
    func tagsScreenData() async throws {
        let (database, _) = try await makeFilledDatabase()
        let stores = database.stores(time: FixedTimeSource(.testReference))
        _ = try await stores.entries.totals(startingIn: nil)  // warm-up

        let started = ContinuousClock.now
        var tags = stores.tags.observeTags(includeArchived: true).makeAsyncIterator()
        var week = stores.entries.observeTotals(startingIn: interval(from: 0, length: 7 * 86_400))
            .makeAsyncIterator()
        var allTime = stores.entries.observeTotals(startingIn: nil).makeAsyncIterator()
        let loadedTags = try await tags.next()
        let loadedWeek = try await week.next()
        let loadedAll = try await allTime.next()
        let elapsed = ContinuousClock.now - started

        print("PERF tags screen data: \(elapsed)")
        #expect(loadedTags?.count == Self.tagCount)
        #expect(loadedWeek != nil)
        #expect(loadedAll?.overall.entryCount == Self.entryCount)
        #expect(elapsed < .milliseconds(100))
    }
}
