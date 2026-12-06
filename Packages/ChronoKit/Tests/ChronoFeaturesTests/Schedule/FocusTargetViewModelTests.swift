import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

private let english = Locale(identifier: "en_US_POSIX")

@Suite("Focus target footer (spec schedule criteria 2 and 5)")
@MainActor
struct FocusTargetViewModelTests {
    private let stores = InMemoryStores().stores
    private let days = ManualDayChangeSource()
    private let time = ManualTimeSource(december(7, 15))

    private var model: FocusTargetViewModel {
        FocusTargetViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: scheduleCalendar), days: days,
            time: time, calendar: scheduleCalendar)
    }

    private func logMorning() async throws {
        try await stores.entries.insert(
            TimeEntry(
                title: "Morning", startedAt: december(7, 8), endedAt: december(7, 14, 10), activeDuration: .minutes(370)
            )
        )
        try await stores.activeSession.save(ActiveSession(title: "Now", firstStartedAt: december(7, 14, 30)))
    }

    @Test("Today's entry and the running session add up against the target, minute by minute")
    func today() async throws {
        try await logMorning()
        let model = model
        let running = Task { await model.run() }
        defer { running.cancel() }

        await eventually { model.isRunning && model.target == .hours(8) && model.logged == .minutes(400) }
        #expect(model.value(locale: english) == "6h 40m / 8h")
        time.now = december(7, 15, 1)
        #expect(model.value(locale: english) == "6h 41m / 8h")
    }

    @Test("A run started on a new day isn't overwritten by an older run that hasn't stopped yet")
    func olderRunIgnored() async throws {
        let model = model
        let old = Task { await model.run() }
        defer { old.cancel() }
        await eventually { model.target == .hours(8) }
        // Saturday: the card comes back and starts again before the old run has seen any day change.
        time.now = december(12, 10)
        let new = Task { await model.run() }
        defer { new.cancel() }
        await eventually { model.target == .zero }

        var settings = ScheduleDefaults.settings
        settings.weeklyTarget = .minutes(2_250)
        try await ScheduleRepository.save(settings, to: stores.settings)
        try await Task.sleep(for: .milliseconds(50))
        #expect(model.target == .zero, "Monday's new target must not land on Saturday")
    }

    @Test("A save changes the target, and a new day starts again")
    func changes() async throws {
        try await logMorning()
        let model = model
        let running = Task { await model.run() }
        defer { running.cancel() }
        await eventually { model.target == .hours(8) }

        var settings = ScheduleDefaults.settings
        settings.weeklyTarget = .minutes(2_250)
        try await ScheduleRepository.save(settings, to: stores.settings)
        await eventually { model.target == .minutes(450) }
        #expect(model.value(locale: english) == "6h 40m / 7h 30m")

        try await stores.activeSession.discard()
        time.now = december(12, 10)
        days.send()
        await eventually { model.target == .zero && model.logged == .zero && !model.isRunning }
        #expect(model.value(locale: english).hasSuffix("/ day off"))
    }

    @Test(
        "A marked day shows its kind: vacation expects nothing, time off in lieu keeps the target (spec schedule D30)")
    func dayOffKinds() async throws {
        let model = model
        let running = Task { await model.run() }
        defer { running.cancel() }
        await eventually { model.target == .hours(8) }
        let today = DayKey(december(7, 15), calendar: scheduleCalendar)

        try await stores.daysOff.setDaysOff(.vacation, for: [today])
        await eventually { model.dayOffKind == .vacation }
        #expect(model.value(locale: english) == "0m / Vacation")
        #expect(model.fraction == 0)

        try await stores.daysOff.setDaysOff(.timeOffInLieu, for: [today])
        await eventually { model.dayOffKind == .timeOffInLieu && model.target == .hours(8) }
        #expect(model.value(locale: english) == "0m / 8h · TOIL")

        try await stores.daysOff.setDaysOff(nil, for: [today])
        await eventually { model.dayOffKind == nil }
        #expect(model.value(locale: english) == "0m / 8h")
    }

    @Test("Nothing is followed after the view goes away")
    func cancellation() async {
        let model = model
        let running = Task { await model.run() }
        await eventually { days.subscriberCount == 1 }

        running.cancel()
        await running.value

        await eventually { days.subscriberCount == 0 }
    }
}
