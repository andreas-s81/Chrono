import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

private func day(_ number: Int) -> DayKey { DayKey(year: 2026, month: 12, day: number) }

/// Spec timeline D17 criteria 1–7 through the timeline's view model. Today is Wednesday 9 December 2026, 15:00.
@Suite("Timeline: Log Default Workday (spec timeline D17)", .timeLimit(.minutes(1)))
@MainActor
struct TimelineWorkdayTests {
    @Test("On a past workday it creates 09:00–17:30 with lunch, titled Work, and selects it; a second click is refused")
    func logsTheWorkday() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        let following = await harness.following()
        defer { following.cancel() }
        model.select(day: day(7))

        #expect(model.canLogDefaultWorkday)
        await model.logDefaultWorkday()

        let created = try #require(try await harness.allEntries.first)
        #expect(created.title == "Work")
        #expect((created.startedAt, created.endedAt) == (december(7, 9), december(7, 17, 30)))
        #expect(created.pauses.map(\.kind) == [.manual])
        #expect(created.pauses.first?.startedAt == december(7, 12))
        #expect(created.activeDuration == .minutes(7 * 60 + 45))
        #expect(model.selection == .entry(created.id))
        await eventually { model.defaultWorkday == .failure(.hasEntries) }
        #expect(!model.canLogDefaultWorkday)
        await model.logDefaultWorkday()
        #expect(try await harness.allEntries.count == 1)
    }

    @Test("A second click while the first is being stored makes no second entry")
    func twice() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        let following = await harness.following()
        defer { following.cancel() }
        model.select(day: day(7))
        async let first: Void = model.logDefaultWorkday()
        async let second: Void = model.logDefaultWorkday()
        _ = await (first, second)
        #expect(try await harness.allEntries.count == 1)
    }

    @Test("The configured title, window, lunch length and lunch start are used, and a change reaches the button")
    func configured() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        let following = await harness.following()
        defer { following.cancel() }
        model.select(day: day(7))
        var settings = ScheduleDefaults.settings
        settings.defaultTitle = "Focus"
        settings.coreWindow = CoreWindow(start: TimeOfDay(hour: 8, minute: 30), end: TimeOfDay(hour: 16))
        settings.automation.lunch = LunchRule(
            deduction: .minutes(30), threshold: .hours(5), start: TimeOfDay(hour: 12, minute: 30))
        try await ScheduleRepository.save(settings, to: harness.stores.settings)
        await eventually { model.schedule.coreWindow.start == TimeOfDay(hour: 8, minute: 30) }

        await model.logDefaultWorkday()

        let created = try #require(try await harness.allEntries.first)
        #expect(created.title == "Focus")
        #expect((created.startedAt, created.endedAt) == (december(7, 8, 30), december(7, 16)))
        #expect(
            (created.pauses.first?.startedAt, created.pauses.first?.endedAt) == (december(7, 12, 30), december(7, 13)))
    }

    @Test("With automation off the entry has no pause")
    func automationOff() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        let following = await harness.following()
        defer { following.cancel() }
        model.select(day: day(7))
        var settings = ScheduleDefaults.settings
        settings.automation.isEnabled = false
        try await ScheduleRepository.save(settings, to: harness.stores.settings)
        await eventually { !model.schedule.automation.isEnabled }

        await model.logDefaultWorkday()

        #expect(try await harness.allEntries.first?.pauses.isEmpty == true)
    }

    @Test("Each day that can't take it says why: weekend, tomorrow, a day off, entries, a running timer")
    func refusals() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        _ = try await harness.insert("Meeting", day: 8, from: (10, 0), to: (11, 0))
        try await harness.stores.daysOff.setDaysOff(.timeOffInLieu, for: [day(4)])
        let following = await harness.following()
        defer { following.cancel() }
        await eventually { model.dayOff(on: day(4)) == .timeOffInLieu }

        model.select(day: day(5))  // Saturday
        #expect(model.defaultWorkday == .failure(.noTarget))
        model.select(day: day(10))
        #expect(model.defaultWorkday == .failure(.future))
        model.select(day: day(4))
        #expect(model.defaultWorkday == .failure(.dayOff(.timeOffInLieu)))
        model.select(day: day(8))
        #expect(model.defaultWorkday == .failure(.hasEntries))

        await harness.controls.start()
        await eventually { harness.controls.session != nil }
        harness.time.now = december(9, 15, 30)
        model.goToToday()
        #expect(model.defaultWorkday == .failure(.timerRunning))
        model.select(day: day(7))
        #expect(model.canLogDefaultWorkday, "a past day is free even while a timer runs today")
    }

    @Test("A write that fails is reported and selects nothing")
    func failure() async throws {
        let harness = try await TimelineHarness()
        let memory = InMemoryStores()
        let stores = Stores(
            tags: memory.tags, entries: RefusingEntryStore(), activeSession: memory.activeSession,
            settings: memory.settings, targetOverrides: memory.targetOverrides, holidays: memory.holidays,
            daysOff: memory.daysOff)
        let model = TimelineViewModel(
            stores: stores, controls: harness.controls,
            targets: DailyTargetService(stores: stores, calendar: scheduleCalendar), calendar: scheduleCalendar,
            defaults: harness.defaults.defaults)
        model.select(day: day(7))
        let following = Task { await model.follow() }
        defer { following.cancel() }
        await eventually { model.isLoaded && !model.targets.isEmpty }

        await model.logDefaultWorkday()

        #expect(model.failure != nil)
        #expect(model.selection == nil)
    }
}

/// Reads nothing and refuses every write.
private struct RefusingEntryStore: EntryStore {
    func entries(overlapping interval: DateInterval) async throws -> [TimeEntry] { [] }
    func entry(id: TimeEntry.ID) async throws -> TimeEntry? { nil }
    func insert(_ entry: TimeEntry) async throws { throw PersistenceError.notFound }
    func update(_ entry: TimeEntry) async throws { throw PersistenceError.notFound }
    func insertMakingRoom(_ entry: TimeEntry) async throws -> EntryTrimPlan { throw PersistenceError.notFound }
    func updateMakingRoom(_ entry: TimeEntry) async throws -> EntryTrimPlan { throw PersistenceError.notFound }
    func delete(id: TimeEntry.ID) async throws { throw PersistenceError.notFound }
    func totals(startingIn interval: DateInterval?) async throws -> EntryTotalsReport {
        throw PersistenceError.notFound
    }
    func observeTotals(startingIn interval: DateInterval?) -> AsyncThrowingStream<EntryTotalsReport, any Error> {
        AsyncThrowingStream { $0.finish() }
    }
    func observeEntries(overlapping interval: DateInterval) -> AsyncThrowingStream<[TimeEntry], any Error> {
        AsyncThrowingStream {
            $0.yield([])
            $0.finish()
        }
    }
}
