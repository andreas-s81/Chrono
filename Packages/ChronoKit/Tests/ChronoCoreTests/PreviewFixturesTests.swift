import ChronoCore
import Foundation
import Testing

@Suite("PreviewFixtures")
struct PreviewFixturesTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!  // fixed zone keeps the test deterministic
        return calendar
    }

    @Test("Every fixture passes validation unchanged")
    func fixturesAreValid() throws {
        let day = PreviewFixtures.SampleDay(calendar: calendar)
        for tag in day.tags { #expect(try tag.validated() == tag) }
        for entry in day.entries { #expect(try entry.validated() == entry) }
        #expect(try day.session.validated() == day.session)
    }

    @Test("Matches the design: three tags, three finished entries, one running session")
    func matchesTheDesign() {
        let day = PreviewFixtures.SampleDay(calendar: calendar)
        #expect(day.tags.map(\.name) == ["deepwork", "interface", "engineering"])
        #expect(
            day.entries.map(\.title) == [
                "Swift 6 Concurrency & CADisplayLink Audit",
                "Design System Figma Token Sync & SVG Export",
                "Refactoring telemetry ingestion pipeline",
            ])
        #expect(day.entries.map(\.activeDuration) == [.seconds(6_300), .seconds(4_500), .seconds(6_138)])
        #expect(day.session.title == "Refactoring telemetry ingestion pipeline & unit test suite")
        #expect(day.session.isRunning)
    }

    @Test("At the preview time the running session shows 01:42:24, as in the screenshot")
    func runningSessionMatchesHeroClock() throws {
        let day = PreviewFixtures.SampleDay(calendar: calendar)
        try #require(day.session.isRunning)
        let elapsed = Duration.between(day.session.firstStartedAt, day.now) - day.session.pauses.totalDuration
        #expect(elapsed == .seconds(6_144))  // 01:42:24
    }

    @Test("Entries use the design's wall-clock times in the given calendar")
    func entriesUseDesignTimes() {
        let day = PreviewFixtures.SampleDay(calendar: calendar)
        let times = day.entries.map {
            calendar.dateComponents([.hour, .minute], from: $0.startedAt)
        }
        #expect(times.map(\.hour) == [9, 11, 14])
        #expect(times.map(\.minute) == [15, 30, 18])
    }

    @Test("Loads into the in-memory stores")
    func loadsIntoStores() async throws {
        let day = PreviewFixtures.SampleDay(calendar: calendar)
        let stores = InMemoryStores()

        try await day.load(into: stores.stores)

        #expect(try await stores.tags.tags(includeArchived: false) == day.tags)
        let dayInterval = try #require(calendar.dateInterval(of: .day, for: day.now))
        #expect(try await stores.entries.entries(overlapping: dayInterval) == day.entries)
        #expect(try await stores.activeSession.load() == day.session)
    }
}

@Suite("PreviewFixtures.TagCatalog")
struct TagCatalogFixtureTests {
    @Test("The five design tags load into the fakes with their targets, codes and types")
    func loads() async throws {
        let stores = InMemoryStores()
        try await PreviewFixtures.TagCatalog().load(into: stores.stores)
        let tags = try await stores.tags.tags(includeArchived: false)
        #expect(tags.map(\.name) == ["deep-work", "learning", "writing", "admin", "fitness"])
        #expect(tags.compactMap(\.weeklyTarget).reduce(.zero, +) == .hours(37))
        #expect(tags.map(\.shortCode) == ["DW", "LRN", "WRT", "ADM", "FIT"])
    }

    @Test("All-time totals match the design, 536h 45m over ten entries")
    func allTime() async throws {
        let stores = InMemoryStores()
        try await PreviewFixtures.TagCatalog().load(into: stores.stores)
        let totals = try await stores.entries.totals(startingIn: nil)
        #expect(totals.overall == EntryTotals(entryCount: 10, activeDuration: .minutes(32_205)))
    }
}
