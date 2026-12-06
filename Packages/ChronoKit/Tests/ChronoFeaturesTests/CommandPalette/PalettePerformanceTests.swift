import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

/// Spec command-palette criterion 5 (Debug build, this Mac): 10,000 entries indexed when the palette opens, and a
/// keystroke filtering them. The fetch from the database is measured in `ChronoDataTests.PerformanceTests`.
@MainActor
@Suite("Palette performance", .serialized)
struct PalettePerformanceTests {
    private static let entryCount = 10_000

    @Test("Indexing 10,000 entries and filtering them on a keystroke each stay within their budgets")
    func indexAndFilter() async throws {
        let memory = InMemoryStores()
        let tag = ChronoCore.Tag(name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)
        try await memory.stores.tags.insert(tag)
        for index in 0..<Self.entryCount {
            let start = december(1, 9).addingTimeInterval(Double(index) * 4_000)
            try await memory.stores.entries.insert(
                TimeEntry(
                    title: "Entry number \(index) with café notes", startedAt: start,
                    endedAt: start.addingTimeInterval(1_800), activeDuration: .minutes(30),
                    notes: "Some longer notes about item \(index)", tagIDs: [tag.id]))
        }
        let model = CommandPaletteViewModel(
            stores: memory.stores, canPresent: { true }, actions: .init(go: { _ in }, show: { _ in }, open: { _ in }))

        let loadTime = await fastest { await model.load() }

        // A query nothing matches reads every candidate: the slowest keystroke there is.
        model.query = "cafe 99"
        let found = model.items.count
        // Each run types a different query that matches nothing, so none is answered from the last one.
        var misses = ["zzzz", "zzzy", "zzzx"].makeIterator()
        let keyTime = await fastest { model.query = misses.next() ?? "zzzw" }

        print("PERF palette index 10k: \(loadTime), keystroke: \(keyTime)")
        #expect(found > 0)
        #expect(model.sections.isEmpty)
        #expect(loadTime < .milliseconds(150) * budgetScale)
        #expect(keyTime < .milliseconds(50) * budgetScale)
    }
}
