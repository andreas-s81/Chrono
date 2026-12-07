import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

private let english = Locale(identifier: "en_US_POSIX")

private func key(_ day: Int, month: Int = 12) -> DayKey { DayKey(year: 2026, month: month, day: day) }

@MainActor
private func days(_ stores: Stores, time: any TimeSource) -> DaysOffViewModel {
    DaysOffViewModel(
        stores: stores, targets: DailyTargetService(stores: stores, calendar: scheduleCalendar), time: time,
        calendar: scheduleCalendar)
}

/// Spec timeline D24, D25 (rules in schedule D30, criteria 13): the card's rows and counts for one year, and the
/// sheet that marks a range. Today is Monday 7 December 2026.
@Suite("Days Off card and sheet (spec timeline D24, D25)")
@MainActor
struct DaysOffViewModelTests {
    private let harness = ScheduleHarness()
    private let model: DaysOffViewModel

    init() {
        model = days(harness.stores, time: harness.time)
    }

    private func choose(_ first: Int, _ last: Int, kind: DayOffKind = .vacation) async {
        model.kind = kind
        model.from = december(first, 12)
        model.to = december(last, 12)
        await model.refreshPlan()
    }

    @Test("Two weeks over a weekend: the weekend is skipped and named, and 10 days are marked as one row")
    func range() async throws {
        let running = Task { await model.run(year: 2026) }
        defer { running.cancel() }
        await model.beginAdding(.vacation, on: key(7))
        #expect(model.isAdding)
        #expect(model.previewLine(locale: english) == "1 day will be marked")

        await choose(7, 18)

        #expect(model.previewLine(locale: english) == "10 days will be marked · skips 2 days outside your workweek")
        #expect(model.canAdd)
        await model.add()
        #expect(!model.isAdding)
        await eventually { model.rows.count == 1 }
        let row = try #require(model.rows.first)
        #expect(model.title(of: row, locale: english) == "Mon, Dec 7 – Fri, Dec 18 · Vacation · 10 days")
        #expect(model.counts == [.vacation: 10])
        #expect(model.countsLine == "Vacation 10")
    }

    @Test("The menu's kind and the selected day open the sheet")
    func preset() async {
        #expect(model.year == 2026)
        #expect(model.countsLine == nil)
        await model.beginAdding(.sick, on: key(9))
        #expect(model.isAdding)
        #expect(model.kind == .sick)
        #expect(model.chosenRange == key(9)...key(9))
        #expect(model.previewLine(locale: english) == "1 day will be marked")
    }

    @Test("A range across New Year is listed in each year with that year's days; Remove takes only those")
    func acrossNewYear() async throws {
        let next = DayKey(year: 2027, month: 1, day: 8)
        try await harness.stores.daysOff.setDaysOff(
            .vacation,
            for: [key(28), key(29), key(30), key(31), DayKey(year: 2027, month: 1, day: 1)]
                + (4...8).map {
                    DayKey(year: 2027, month: 1, day: $0)
                })
        var running = Task { await model.run(year: 2026) }
        await eventually { model.rows.count == 1 }
        #expect(model.rows.first?.first == key(28) && model.rows.first?.last == key(31))
        #expect(model.counts == [.vacation: 4])

        await model.remove(try #require(model.rows.first))
        await eventually { model.rows.isEmpty }
        running.cancel()

        running = Task { await model.run(year: 2027) }
        defer { running.cancel() }
        await eventually { model.rows.count == 1 }
        #expect(model.year == 2027)
        #expect(model.rows.first?.last == next)
        #expect(model.counts == [.vacation: 6])
    }

    @Test("A public holiday that lowers the target is skipped and listed; with the quota not adjusting it is marked")
    func holiday() async throws {
        try await harness.stores.holidays.replaceHolidays(
            [PublicHoliday(day: key(25), localName: "Weihnachten", name: "Christmas Day")], countryCode: "DE",
            year: 2026, fetchedAt: december(1))
        var settings = ScheduleDefaults.settings
        settings.holidays = HolidaySettings(region: HolidayRegion(countryCode: "DE"), adjustsQuota: true)
        try await ScheduleRepository.save(settings, to: harness.stores.settings)

        await choose(24, 28)  // Thursday to Monday

        let skipped = model.plan?.skipped
        #expect(
            skipped == [
                DaySkip(day: key(25), reason: .publicHoliday), DaySkip(day: key(26), reason: .notWorkday),
                DaySkip(day: key(27), reason: .notWorkday),
            ])
        #expect(
            model.previewLine(locale: english)
                == "2 days will be marked · skips 2 days outside your workweek and Fri, Dec 25 (public holiday)")

        settings.holidays.adjustsQuota = false
        try await ScheduleRepository.save(settings, to: harness.stores.settings)
        await model.refreshPlan()
        #expect(model.plan?.markable.contains(key(25)) == true)
    }

    @Test("Days that already have entries are counted in a warning, and marking is still allowed")
    func warning() async throws {
        try await harness.stores.entries.insert(
            TimeEntry(title: "Work", startedAt: december(8, 9), endedAt: december(8, 12), activeDuration: .hours(3)))
        try await harness.stores.entries.insert(
            TimeEntry(title: "More", startedAt: december(9, 9), endedAt: december(9, 12), activeDuration: .hours(3)))
        try await harness.stores.entries.insert(
            TimeEntry(
                title: "Weekend", startedAt: december(12, 9), endedAt: december(12, 12), activeDuration: .hours(3)))

        await choose(7, 13)

        #expect(model.entriesWarning == "Entries exist on 2 days", "the Saturday can't be marked, so it isn't counted")
        #expect(model.canAdd)
        await choose(14, 15)
        #expect(model.entriesWarning == nil)
    }

    @Test("A range that ends before it starts, or holds nothing markable, can't be added")
    func nothingToMark() async {
        await choose(12, 13)  // Saturday and Sunday
        #expect(model.previewLine(locale: english) == "No day in this range can be marked.")
        #expect(!model.canAdd)

        model.from = december(10, 12)
        model.to = december(9, 12)
        await model.refreshPlan()
        #expect(model.plan == nil)
        #expect(model.previewLine(locale: english) == nil)
        #expect(!model.canAdd)
        await model.add()
        #expect(model.failure == nil)
    }

    @Test("Marking replaces an earlier kind; Remove deletes the whole run and nothing else")
    func replaceAndRemove() async throws {
        let running = Task { await model.run(year: 2026) }
        defer { running.cancel() }
        await choose(7, 11)
        await model.add()
        await choose(9, 9, kind: .sick)
        await model.add()
        await eventually { model.rows.map(\.kind) == [.vacation, .sick, .vacation] }
        #expect(model.rows.map(\.count) == [2, 1, 2])

        await model.remove(model.rows[1])
        await eventually { model.rows.count == 2 }
        let left = try await harness.stores.daysOff.daysOff(in: key(1)...key(31))
        #expect(Set(left.keys) == [key(7), key(8), key(10), key(11)])
    }

    @Test("Time off in lieu keeps its target, so a row of it sits beside vacation without merging")
    func kindsDoNotMerge() async {
        let running = Task { await model.run(year: 2026) }
        defer { running.cancel() }
        await choose(7, 7)
        await model.add()
        await choose(8, 8, kind: .timeOffInLieu)
        await model.add()
        await eventually { model.rows.count == 2 }
        #expect(model.countsLine == "Vacation 1 · TOIL 1")
    }

    @Test("A failed write shows the reason, keeps the sheet open and writes nothing")
    func failure() async throws {
        let memory = InMemoryStores()
        let stores = Stores(
            tags: memory.tags, entries: memory.entries, activeSession: memory.activeSession, settings: memory.settings,
            targetOverrides: memory.targetOverrides, holidays: memory.holidays, daysOff: FailingDayOffStore())
        let model = days(stores, time: harness.time)
        model.from = december(7, 12)
        model.to = december(7, 12)
        await model.refreshPlan()
        model.isAdding = true

        await model.add()

        #expect(model.failure?.hasPrefix("Couldn't change the days off.") == true)
        #expect(model.isAdding)
    }
}

/// A day-off store that refuses every write and reads nothing.
private struct FailingDayOffStore: DayOffStore {
    func daysOff(in range: ClosedRange<DayKey>) async throws -> [DayKey: DayOffKind] { [:] }
    func setDaysOff(_ kind: DayOffKind?, for days: [DayKey]) async throws { throw PersistenceError.notFound }
    func observeDaysOff(in range: ClosedRange<DayKey>) -> AsyncThrowingStream<[DayKey: DayOffKind], any Error> {
        AsyncThrowingStream { $0.yield([:]) }
    }
}
