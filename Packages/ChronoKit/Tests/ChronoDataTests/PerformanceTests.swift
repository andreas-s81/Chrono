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

    @Test("The tracker's day, 50 entries in 10,000, arrives well within 100 ms (tracker criterion 11)")
    func trackerData() async throws {
        let (database, _) = try await makeFilledDatabase()
        let stores = database.stores(time: FixedTimeSource(.testReference))
        let day: TimeInterval = 86_400
        let today = interval(from: 100 * day, length: day)
        for index in 0..<50 {
            try await stores.entries.insert(
                makeEntry("Today \(index)", at: 100 * day + Double(index) * 900, length: 600, tags: []))
        }
        let twoDays = DateInterval(start: today.start.addingTimeInterval(-day), end: today.end)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        _ = try await stores.entries.entries(overlapping: twoDays)  // warm-up
        let now = today.start.addingTimeInterval(day / 2)

        let started = ContinuousClock.now
        var values = stores.entries.observeEntries(overlapping: twoDays).makeAsyncIterator()
        let entries = try #require(try await values.next())
        let rows = DayLog.rows(entries: entries, session: nil, at: now, calendar: calendar)
        let sections = DayLog.sections(of: rows, filter: nil, calendar: calendar)
        let stats = DayStats.make(entries: entries, session: nil, target: .hours(8), at: now, calendar: calendar)
        let elapsed = ContinuousClock.now - started

        print("PERF tracker day (\(rows.count) rows): \(elapsed)")
        #expect(rows.count >= 50)
        #expect(!sections.isEmpty)
        #expect(stats.sessionCount == rows.count)
        #expect(elapsed < .milliseconds(100))
    }

    @Test("A week's and a month's timeline, among 10,000 entries, arrive within 100 and 150 ms (timeline criterion 10)")
    func timelineData() async throws {
        let (database, _) = try await makeFilledDatabase()
        let stores = database.stores(time: FixedTimeSource(.testReference))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        calendar.firstWeekday = 2
        // The entries run from the helper's base for two years; this is the middle of day 100.
        let now = interval(from: 100.5 * 86_400, length: 1).start
        let selected = DayKey(now, calendar: calendar)
        let week = TimelineSpan.days(.week, around: selected, calendar: calendar)
        let month = TimelineSpan.days(.month, around: selected, calendar: calendar)
        _ = try await stores.entries.entries(overlapping: interval(from: 0, length: 86_400))  // warm-up

        func load(_ shown: [DayKey], scope: TimelineScope) async throws -> (blocks: Int, logged: Duration) {
            // What the screen reads: the shown days, the selected week and the week before it.
            let before = week.compactMap { $0.adding(days: -week.count) }
            let all = shown + week + before
            let range = try #require(all.min())...(try #require(all.max()))
            let span = try #require(
                TimelineSpan.interval(of: [range.lowerBound, range.upperBound], calendar: calendar))
            var values = stores.entries.observeEntries(overlapping: span).makeAsyncIterator()
            let entries = try #require(try await values.next())
            let rows = LogRow.all(entries: entries, session: nil)
            let blocks = shown.flatMap { TimelineLayout.blocks(of: rows, on: $0, at: now, calendar: calendar) }
            let summary = WeekSummary.make(
                week: week, entries: entries, session: nil, targets: [:], at: now, calendar: calendar)
            let input = MonthSummary.Input(entries: entries, session: nil, targets: [:], tagOrder: [])
            _ = scope == .month ? MonthSummary.days(shown, input: input, at: now, calendar: calendar) : []
            return (blocks.count, summary.logged)
        }

        let weekStarted = ContinuousClock.now
        let weekData = try await load(week, scope: .week)
        let weekTime = ContinuousClock.now - weekStarted
        let monthStarted = ContinuousClock.now
        let monthData = try await load(month, scope: .month)
        let monthTime = ContinuousClock.now - monthStarted

        print(
            "PERF timeline week (\(weekData.blocks) blocks): \(weekTime), month (\(monthData.blocks) blocks): \(monthTime)"
        )
        #expect(weekData.blocks > 50)
        #expect(monthData.blocks > 300)
        #expect(weekTime < .milliseconds(100))
        #expect(monthTime < .milliseconds(150))
    }

    @Test(
        "What the analytics screen loads, among 10,000 entries over two years, meets its budgets (analytics criterion 8)"
    )
    func analyticsData() async throws {
        let (database, _) = try await makeFilledDatabase()
        let stores = database.stores(time: FixedTimeSource(.testReference))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        calendar.firstWeekday = 2
        // The end of the data: the last year of it is what the streak's lookback loads.
        let now = interval(from: 729.5 * 86_400, length: 1).start
        let service = DailyTargetService(stores: stores, calendar: calendar)
        _ = try await stores.entries.entries(overlapping: interval(from: 0, length: 86_400))  // warm-up

        func load(_ range: AnalyticsRange) async throws -> (Duration, Int) {
            let period = AnalyticsPeriod.make(range, today: DayKey(now, calendar: calendar))
            let window = try #require(period.entryInterval(calendar: calendar))
            let started = ContinuousClock.now
            var entries = stores.entries.observeEntries(overlapping: window).makeAsyncIterator()
            let loaded = try #require(try await entries.next())
            let first = try #require(period.days.first)
            let last = DayKey(window.start, calendar: calendar)
            let targets = try await service.targets(in: min(first, last)...period.today)
            var previous = Duration.zero
            if let whole = period.previousWholeInterval(calendar: calendar) {
                previous = try await stores.entries.totals(startingIn: whole).overall.activeDuration
            }
            let aggregates = AnalyticsAggregates(
                AnalyticsInput(
                    period: period, entries: loaded, previousWholeTotal: previous, previousLastDay: [],
                    targets: targets, tagOrder: []),
                calendar: calendar)
            let report = aggregates.report(session: nil, at: now, calendar: calendar)
            return (ContinuousClock.now - started, report.days.count)
        }

        let ninety = try await load(.ninetyDays)
        let year = try await load(.yearToDate)
        print("PERF analytics 90D: \(ninety.0) (\(ninety.1) days), YTD: \(year.0) (\(year.1) days)")
        #expect(ninety.0 < .milliseconds(150))
        #expect(year.0 < .milliseconds(250))
    }

    @Test("What the command palette reads when it opens, all 10,000 entries and the tags, takes under 150 ms")
    func paletteData() async throws {
        let (database, _) = try await makeFilledDatabase()
        let stores = database.stores(time: FixedTimeSource(.testReference))
        _ = try await stores.entries.entries(overlapping: interval(from: 0, length: 86_400))  // warm-up

        let started = ContinuousClock.now
        let tags = try await stores.tags.tags(includeArchived: true)
        let entries = try await stores.entries.entries(
            overlapping: DateInterval(start: .distantPast, end: .distantFuture))
        let time = ContinuousClock.now - started
        print("PERF palette load: \(time) (\(entries.count) entries, \(tags.count) tags)")
        #expect(entries.count == Self.entryCount)
        #expect(time < .milliseconds(150))
    }
}
