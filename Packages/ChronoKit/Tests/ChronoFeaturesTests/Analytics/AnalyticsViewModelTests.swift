import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

/// The analytics view model on fakes. Today is Wednesday 9 December 2026, 15:00; weeks start on Monday.
@MainActor
struct AnalyticsHarness {
    let stores: Stores
    let time = ManualTimeSource(december(9, 15))
    let dayChanges = ManualDayChangeSource()
    let model: AnalyticsViewModel
    /// The app's one balance, which the app follows, not the screen.
    let overtime: OvertimeViewModel
    let tag = ChronoCore.Tag(name: "deep", colorHex: "#ff6b35", sortOrder: 0)

    init(stores: Stores? = nil, insertTag: Bool = true) async throws {
        self.stores = stores ?? InMemoryStores().stores
        let targets = DailyTargetService(stores: self.stores, calendar: scheduleCalendar)
        overtime = OvertimeViewModel(
            stores: self.stores, targets: targets, calendar: scheduleCalendar,
            monthCount: AnalyticsLimits.overtimeMonths)
        model = AnalyticsViewModel(
            stores: self.stores, targets: targets, overtime: overtime, days: dayChanges, time: time,
            calendar: scheduleCalendar)
        if insertTag { try await self.stores.tags.insert(tag) }
    }

    func insert(day: Int, from: Int, to: Int, month: Int = 12, year: Int = 2026, tags: [UUID] = []) async throws {
        var start = DateComponents(year: year, month: month, day: day, hour: from)
        var end = DateComponents(year: year, month: month, day: day, hour: to)
        start.timeZone = scheduleCalendar.timeZone
        end.timeZone = scheduleCalendar.timeZone
        let entry = ManualEntry.entry(
            title: "work", startedAt: scheduleCalendar.date(from: start) ?? .distantPast,
            endedAt: scheduleCalendar.date(from: end) ?? .distantPast, tagIDs: tags, notes: nil)
        try await stores.entries.insert(entry)
    }

    func following() -> Task<Void, Never> {
        let (model, overtime, days, time) = (model, overtime, dayChanges, time)
        return Task {
            async let screen: Void = model.run()
            async let balance: Void = overtime.run(days: days, time: time)
            _ = await (screen, balance)
        }
    }
}

@Suite("AnalyticsViewModel (spec analytics D1, D3, D15)", .timeLimit(.minutes(1)))
@MainActor
struct AnalyticsViewModelTests {
    @Test("A marked day is a day off in the figures and changing the marker updates them (spec analytics D18)")
    func daysOff() async throws {
        let harness = try await AnalyticsHarness()
        try await harness.insert(day: 7, from: 9, to: 17)
        try await harness.insert(day: 9, from: 9, to: 17)
        let task = harness.following()
        defer { task.cancel() }
        await eventually(within: .seconds(30)) { harness.model.isLoaded }
        let tuesday = DayKey(year: 2026, month: 12, day: 8)
        #expect(harness.model.report(at: harness.time.now)?.compliance?.of == 3)

        try await harness.stores.daysOff.setDaysOff(.timeOffInLieu, for: [tuesday])

        await eventually(within: .seconds(30)) { harness.model.report(at: harness.time.now)?.compliance?.of == 2 }
        #expect(harness.model.report(at: harness.time.now)?.days.first { $0.day == tuesday }?.target == .zero)
    }

    @Test("Opens on 30 days and shows nothing until every source has delivered")
    func opening() async throws {
        let harness = try await AnalyticsHarness()
        #expect(harness.model.range == .thirtyDays)
        #expect(harness.model.report(at: harness.time.now) == nil)

        let task = harness.following()
        await eventually(within: .seconds(30)) { harness.model.isLoaded }
        #expect(harness.model.report(at: harness.time.now)?.days.count == 30)
        task.cancel()
    }

    @Test("Entries, the running session and tags feed the figures, and later changes reach them")
    func figures() async throws {
        let harness = try await AnalyticsHarness()
        try await harness.insert(day: 8, from: 9, to: 12, tags: [harness.tag.id])
        let task = harness.following()
        await eventually(within: .seconds(30)) { harness.model.isLoaded }
        #expect(harness.model.report(at: harness.time.now)?.total == .hours(3))
        #expect(harness.model.tag(harness.tag.id)?.name == "deep")
        #expect(harness.model.tagNames()[harness.tag.id] == "deep")

        try await harness.insert(day: 7, from: 9, to: 11)
        await eventually(within: .seconds(30)) { harness.model.report(at: harness.time.now)?.total == .hours(5) }

        try await harness.stores.activeSession.save(ActiveSession(title: "now", firstStartedAt: december(9, 13)))
        await eventually(within: .seconds(30)) { harness.model.report(at: harness.time.now)?.total == .hours(7) }
        task.cancel()
    }

    @Test("Choosing a range reloads for it and clears the hover")
    func ranges() async throws {
        let harness = try await AnalyticsHarness()
        let task = harness.following()
        await eventually(within: .seconds(30)) { harness.model.isLoaded }
        harness.model.hoveredDay = DayKey(year: 2026, month: 12, day: 8)

        harness.model.show(.sevenDays)
        #expect(harness.model.hoveredDay == nil)
        task.cancel()
        let again = harness.following()
        await eventually(within: .seconds(30)) { harness.model.report(at: harness.time.now)?.days.count == 7 }
        harness.model.show(.yearToDate)
        again.cancel()
        let last = harness.following()
        await eventually(within: .seconds(30)) { harness.model.report(at: harness.time.now)?.days.count == 343 }
        last.cancel()
    }

    @Test("The change counts the previous period's whole days and its last day up to the same moment")
    func change() async throws {
        let harness = try await AnalyticsHarness()
        harness.model.show(.sevenDays)
        // Previous period: 26 November to 2 December. The last day is cut at 15:00.
        try await harness.insert(day: 27, from: 9, to: 11, month: 11)
        try await harness.insert(day: 2, from: 9, to: 11)
        try await harness.insert(day: 2, from: 16, to: 18)
        try await harness.insert(day: 8, from: 9, to: 15)
        let task = harness.following()
        await eventually(within: .seconds(30)) { harness.model.isLoaded }

        // 6 h this period against 2 h + 2 h before 15:00 on the last day.
        let change = try #require(harness.model.report(at: harness.time.now)?.change)
        #expect(abs(change - 0.5) < 0.000_001)
        task.cancel()
    }

    @Test("Year to date on 1 January has no whole earlier day and counts only the last day's cut")
    func newYear() async throws {
        let harness = try await AnalyticsHarness()
        harness.time.now = december(9, 15)
        harness.model.show(.yearToDate)
        var calendar = scheduleCalendar
        calendar.timeZone = scheduleCalendar.timeZone
        harness.time.now = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 15)))
        // Two years back would be wrongly counted if the empty interval meant all time.
        try await harness.insert(day: 5, from: 9, to: 19, month: 3, year: 2025)
        try await harness.insert(day: 1, from: 9, to: 11, month: 1, year: 2027)
        try await harness.insert(day: 1, from: 9, to: 11, month: 1)
        try await harness.insert(day: 1, from: 16, to: 18, month: 1)
        let task = harness.following()
        await eventually(within: .seconds(30)) { harness.model.isLoaded }
        let report = try #require(harness.model.report(at: harness.time.now))

        #expect(report.days.count == 1)
        #expect(report.total == .hours(2))
        // The previous period is 1 January 2026 alone, cut at 15:00: 2 h, not counting the 10 h of 2025.
        #expect(report.change == 0)
        task.cancel()
    }

    @Test("A day change restarts the subscriptions for the new today")
    func midnight() async throws {
        let harness = try await AnalyticsHarness()
        harness.model.show(.sevenDays)
        let task = harness.following()
        await eventually(within: .seconds(30)) { harness.model.isLoaded }
        #expect(harness.model.report(at: harness.time.now)?.period.today == DayKey(year: 2026, month: 12, day: 9))

        harness.time.now = december(10, 0, 5)
        harness.dayChanges.send()
        await eventually(within: .seconds(30)) {
            harness.model.report(at: harness.time.now)?.period.today == DayKey(year: 2026, month: 12, day: 10)
        }
        task.cancel()
    }

    @Test("A source that fails is reported")
    func failure() async throws {
        let base = InMemoryStores()
        let harness = try await AnalyticsHarness(stores: base.withFailingTags, insertTag: false)
        let task = harness.following()
        await eventually(within: .seconds(30)) { harness.model.failure != nil }
        #expect(harness.model.failure?.contains("analytics") == true)
        task.cancel()

        // A later start (a range or day change) begins without the old message.
        let healthy = try await AnalyticsHarness()
        healthy.model.failure = "old"
        let again = healthy.following()
        await eventually(within: .seconds(30)) { healthy.model.isLoaded }
        #expect(healthy.model.failure == nil)
        again.cancel()
    }

    @Test("A source that fails after loading takes the figures away, so none show stale")
    func failureAfterLoading() async throws {
        let tags = ScriptedTagStore()
        let harness = try await AnalyticsHarness(stores: InMemoryStores().with(tags: tags), insertTag: false)
        let task = harness.following()
        defer { task.cancel() }
        await eventually { harness.model.isLoaded }
        tags.fail(observer: 0)
        await eventually { harness.model.failure != nil }
        #expect(!harness.model.isLoaded)
        #expect(harness.model.report(at: harness.time.now) == nil)
    }

    @Test("While a new range starts, the old follow's values and failures are ignored")
    func olderFollowIgnored() async throws {
        let tags = ScriptedTagStore()
        let harness = try await AnalyticsHarness(stores: InMemoryStores().with(tags: tags), insertTag: false)
        let old = harness.following()
        defer { old.cancel() }
        await eventually { harness.model.isLoaded }
        // The view starts the new follow before the old one has stopped.
        harness.model.show(.sevenDays)
        let new = harness.following()
        defer { new.cancel() }
        // The old figures stay until the new ones are complete, so wait for the new period itself.
        await eventually { harness.model.report(at: harness.time.now)?.days.count == 7 }
        tags.fail(observer: 0)
        try await Task.sleep(for: .milliseconds(50))
        #expect(harness.model.failure == nil)
        #expect(harness.model.report(at: harness.time.now)?.days.count == 7)
        tags.fail(observer: 1)
        await eventually { harness.model.failure != nil }
    }
}
