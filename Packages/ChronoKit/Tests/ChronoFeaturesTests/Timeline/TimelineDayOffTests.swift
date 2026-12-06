import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

private func day(_ number: Int) -> DayKey { DayKey(year: 2026, month: 12, day: number) }

/// Spec schedule D26–D31 and criteria 3, 4, 10: marking from the timeline, and what a marked day shows. Today is
/// Wednesday 9 December 2026, 15:00.
@Suite("Timeline: days off (spec schedule D26–D31)", .timeLimit(.minutes(1)))
@MainActor
struct TimelineDayOffTests {
    @Test("A day without entries is marked at once, changed to another kind, and removed")
    func markAndRemove() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        let following = await harness.following()
        defer { following.cancel() }

        await model.markDayOff(.vacation, on: day(10))
        await eventually { model.dayOff(on: day(10)) == .vacation }
        #expect(model.target(on: day(10)) == .zero)
        #expect(model.pendingDayOff == nil)

        await model.markDayOff(.timeOffInLieu, on: day(10))
        await eventually { model.dayOff(on: day(10)) == .timeOffInLieu }
        #expect(model.target(on: day(10)) == .hours(8))

        await model.removeDayOff(on: day(10))
        await eventually { model.dayOff(on: day(10)) == nil }
        #expect(model.target(on: day(10)) == .hours(8))
    }

    @Test("A day with entries asks first; yes marks it, and nothing is written before")
    func confirmation() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        _ = try await harness.insert("A", day: 9, from: (9, 0), to: (10, 0))
        _ = try await harness.insert("B", day: 9, from: (11, 0), to: (12, 0))
        let following = await harness.following()
        defer { following.cancel() }
        await eventually { model.entryCount(on: day(9)) == 2 }

        await model.markDayOff(.sick, on: day(9))

        #expect(model.pendingDayOff == PendingDayOff(kind: .sick, day: day(9), entryCount: 2))
        #expect(try await harness.stores.daysOff.daysOff(in: day(1)...day(31)).isEmpty)
        await model.confirmDayOff()
        await eventually { model.dayOff(on: day(9)) == .sick }
        #expect(model.pendingDayOff == nil)
        #expect(model.logged(on: day(9)) == .hours(2), "time logged on a day off still counts")
    }

    @Test("A weekend day can't take a marker; a marked one can always be changed or removed")
    func whatCanBeMarked() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        let following = await harness.following()
        defer { following.cancel() }

        #expect(model.canMarkDayOff(on: day(10)))
        #expect(!model.canMarkDayOff(on: day(12)))
        await model.markDayOff(.vacation, on: day(12))
        #expect(model.dayOff(on: day(12)) == nil)
        #expect(model.pendingDayOff == nil)

        try await harness.stores.daysOff.setDaysOff(.vacation, for: [day(12)])
        await eventually { model.dayOff(on: day(12)) == .vacation }
        #expect(model.canMarkDayOff(on: day(12)), "a stale marker on a day that expects nothing can be removed")
        await model.removeDayOff(on: day(12))
        await eventually { model.dayOff(on: day(12)) == nil }
        await model.removeDayOff(on: day(12))
        #expect(model.failure == nil)
    }

    @Test("± and ⌥−/⌥+ do nothing on vacation and sick days, and still change a time off in lieu day")
    func adjusting() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        try await harness.stores.daysOff.setDaysOff(.vacation, for: [day(10)])
        try await harness.stores.daysOff.setDaysOff(.sick, for: [day(11)])
        try await harness.stores.daysOff.setDaysOff(.timeOffInLieu, for: [day(9)])
        let following = await harness.following()
        defer { following.cancel() }
        await eventually { model.dayOff(on: day(11)) == .sick && model.dayOff(on: day(9)) == .timeOffInLieu }

        #expect(!model.canAdjustTarget(on: day(10)))
        #expect(!model.canAdjustTarget(on: day(11)))
        #expect(model.canAdjustTarget(on: day(9)))
        await model.adjustTarget(on: day(10), by: 4)
        #expect(!model.isOverridden(day(10)))
        await model.adjustTarget(on: day(9), by: -4)
        await eventually { model.target(on: day(9)) == .hours(7) }
        #expect(model.isOverridden(day(9)))
    }

    @Test("The breakdown lists a marked day with no target, and the week figures follow the markers")
    func breakdownAndWeek() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        try await harness.stores.daysOff.setDaysOff(.vacation, for: [day(10)])
        try await harness.stores.daysOff.setDaysOff(.timeOffInLieu, for: [day(11)])
        let following = await harness.following()
        defer { following.cancel() }
        await eventually { model.dayOff(on: day(10)) == .vacation && model.dayOff(on: day(11)) == .timeOffInLieu }

        #expect(model.breakdownDays.contains(day(10)))
        #expect(model.summary.target == .hours(32), "vacation shrinks the week; time off in lieu keeps its day")
        #expect(model.monthDays.first { $0.day == day(11) }?.dayOff == .timeOffInLieu)
    }

    @Test("A failed write is reported and changes nothing")
    func failure() async throws {
        let harness = try await TimelineHarness()
        let memory = InMemoryStores()
        let stores = Stores(
            tags: memory.tags, entries: memory.entries, activeSession: memory.activeSession, settings: memory.settings,
            targetOverrides: memory.targetOverrides, holidays: memory.holidays, daysOff: RefusingDayOffStore())
        let model = TimelineViewModel(
            stores: stores, controls: harness.controls,
            targets: DailyTargetService(stores: stores, calendar: scheduleCalendar), calendar: scheduleCalendar,
            defaults: harness.defaults.defaults)
        let following = Task { await model.follow() }
        defer { following.cancel() }
        await eventually { model.isLoaded && !model.targets.isEmpty }

        await model.markDayOff(.vacation, on: day(10))

        #expect(model.failure?.hasPrefix("Couldn't change the day off:") == true)
    }
}

private struct RefusingDayOffStore: DayOffStore {
    func daysOff(in range: ClosedRange<DayKey>) async throws -> [DayKey: DayOffKind] { [:] }
    func setDaysOff(_ kind: DayOffKind?, for days: [DayKey]) async throws { throw PersistenceError.notFound }
    func observeDaysOff(in range: ClosedRange<DayKey>) -> AsyncThrowingStream<[DayKey: DayOffKind], any Error> {
        AsyncThrowingStream { $0.yield([:]) }
    }
}
