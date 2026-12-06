import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

private let english = Locale(identifier: "en_US_POSIX")

private func key(_ day: Int, month: Int = 12) -> DayKey { DayKey(year: 2026, month: month, day: day) }

/// Spec schedule D30 and criteria 13: the card's rows and counts, and the sheet that marks a range.
/// Today is Monday 7 December 2026.
@Suite("Days Off card and sheet (spec schedule D30)")
@MainActor
struct DaysOffViewModelTests {
    private let harness = ScheduleHarness()
    private var model: DaysOffViewModel { harness.model.daysOff }

    private func choose(_ first: Int, _ last: Int, kind: DayOffKind = .vacation) async {
        model.kind = kind
        model.from = december(first, 12)
        model.to = december(last, 12)
        await model.refreshPlan()
    }

    @Test("Two weeks over a weekend: the weekend is skipped and named, and 10 days are marked as one row")
    func range() async throws {
        let running = Task { await model.run() }
        defer { running.cancel() }
        await model.beginAdding()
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
        #expect(model.yearCounts == [DaysOffViewModel.YearCounts(year: 2026, counts: [.vacation: 10])])
        #expect(model.line(of: model.yearCounts[0]) == "2026 · Vacation 10")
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
        let running = Task { await model.run() }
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
        let running = Task { await model.run() }
        defer { running.cancel() }
        await choose(7, 7)
        await model.add()
        await choose(8, 8, kind: .timeOffInLieu)
        await model.add()
        await eventually { model.rows.count == 2 }
        #expect(model.yearCounts.first.map(model.line(of:)) == "2026 · Vacation 1 · TOIL 1")
    }

    @Test("A failed write shows the reason, keeps the sheet open and writes nothing")
    func failure() async throws {
        let memory = InMemoryStores()
        let stores = Stores(
            tags: memory.tags, entries: memory.entries, activeSession: memory.activeSession, settings: memory.settings,
            targetOverrides: memory.targetOverrides, holidays: memory.holidays, daysOff: FailingDayOffStore())
        let failing = ScheduleHarness(stores: stores)
        let model = failing.model.daysOff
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
