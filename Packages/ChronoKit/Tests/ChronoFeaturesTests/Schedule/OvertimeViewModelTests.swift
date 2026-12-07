import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

private let english = Locale(identifier: "en_US_POSIX")

@Suite("Overtime (spec schedule D25)")
@MainActor
struct OvertimeViewModelTests {
    private let stores = InMemoryStores().stores

    /// Thursday 9 h and Saturday 1 h logged, Friday empty; today is Monday 7 December.
    private func logWeek() async throws {
        for (day, hours) in [(3, 9), (5, 1)] {
            try await stores.entries.insert(
                TimeEntry(
                    title: "Work", startedAt: december(day, 9), endedAt: december(day, 9 + hours),
                    activeDuration: .hours(hours)))
        }
    }

    @Test(
        "Typed times read as hours and minutes; anything else is refused",
        arguments: [
            ("37:20", Duration.minutes(2_240)), ("-5:30", .minutes(-330)), ("−5:30", .minutes(-330)),
            ("12.5", .minutes(750)), ("-2.25", .minutes(-135)), (" 8 ", .hours(8)), ("", .zero), ("0:05", .minutes(5)),
        ])
    func parses(text: String, expected: Duration) {
        #expect(OvertimeSeedText.duration(text, locale: english) == expected)
    }

    @Test("Wrong text is nil, and a duration reads back as the same text", arguments: ["abc", "1:75", "1:2:3", "-"])
    func refuses(text: String) {
        #expect(OvertimeSeedText.duration(text, locale: english) == nil)
        #expect(OvertimeSeedText.text(.minutes(2_240)) == "37:20")
        #expect(OvertimeSeedText.text(.minutes(-330)) == "-5:30")
        #expect(OvertimeSeedText.text(.minutes(65)) == "1:05")
        #expect(OvertimeSeedText.text(.zero).isEmpty)
    }

    @Test("With months asked for, the last twelve follow a commit for yesterday; a running session changes nothing")
    func months() async throws {
        try await logWeek()
        let model = OvertimeViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: scheduleCalendar),
            calendar: scheduleCalendar, monthCount: 12)
        let running = Task { await model.follow(today: DayKey(year: 2026, month: 12, day: 7)) }
        defer { running.cancel() }

        await eventually { model.isLoaded && model.breakdown.months.count == 12 }
        let thisMonth = { model.breakdown.months.last?.tally }
        #expect(thisMonth()?.overtime == .hours(-6))
        #expect(model.breakdown.months.first?.firstDay == DayKey(year: 2026, month: 1, day: 1))
        #expect(model.breakdown.months.dropLast().allSatisfy { $0.tally == nil }, "nothing before the first entry")
        #expect(model.breakdown.earlier == nil)
        #expect(model.tallies[DayKey(year: 2026, month: 12, day: 4)]?.overtime == .hours(-8))

        try await stores.activeSession.save(ActiveSession(title: "Now", firstStartedAt: december(7, 9)))
        try await stores.entries.insert(
            TimeEntry(title: "Late", startedAt: december(6, 9), endedAt: december(6, 11), activeDuration: .hours(2)))
        await eventually { thisMonth()?.overtime == .hours(-4) }
        #expect(model.total == .hours(-4), "the session changes nothing; Sunday's entry adds two hours")
    }

    @Test("Without months the footer's model works out no tallies")
    func noMonths() async throws {
        try await logWeek()
        let model = OvertimeViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: scheduleCalendar),
            calendar: scheduleCalendar)
        let running = Task { await model.follow(today: DayKey(year: 2026, month: 12, day: 7)) }
        defer { running.cancel() }
        await eventually { model.isLoaded }
        #expect(model.tallies.isEmpty && model.breakdown == .empty)
        #expect(model.counted == DayKey(year: 2026, month: 12, day: 3)...DayKey(year: 2026, month: 12, day: 6))
    }

    @Test("The balance is the seed plus logged minus target up to yesterday, and follows a new seed")
    func balance() async throws {
        try await logWeek()
        let model = OvertimeViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: scheduleCalendar),
            calendar: scheduleCalendar)
        let running = Task { await model.follow(today: DayKey(year: 2026, month: 12, day: 7)) }
        defer { running.cancel() }

        // Thursday +1, the empty Friday −8, Saturday +1, Sunday nothing.
        await eventually { model.isLoaded && model.accrued == .hours(-6) }
        #expect(model.total == .hours(-6))

        var saved = ScheduleDefaults.settings
        saved.overtimeSeed = .minutes(750)
        try await ScheduleRepository.save(saved, to: stores.settings)
        await eventually { model.total == .minutes(390) }
    }

    @Test("No entries before today means no balance but the seed")
    func empty() async throws {
        var saved = ScheduleDefaults.settings
        saved.overtimeSeed = .hours(3)
        try await ScheduleRepository.save(saved, to: stores.settings)
        let model = OvertimeViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: scheduleCalendar),
            calendar: scheduleCalendar)
        let running = Task { await model.follow(today: DayKey(year: 2026, month: 12, day: 7)) }
        defer { running.cancel() }

        await eventually { model.isLoaded && model.total == .hours(3) }
        #expect(model.accrued == .zero)
    }

    @Test("The app's balance moves on at the day change: yesterday is counted from midnight on")
    func movesOnAtMidnight() async throws {
        try await logWeek()
        let time = ManualTimeSource(december(7, 15))
        let days = ManualDayChangeSource()
        let model = OvertimeViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: scheduleCalendar),
            calendar: scheduleCalendar)
        let running = Task { await model.run(days: days, time: time) }
        defer { running.cancel() }
        await eventually { model.counted?.upperBound == DayKey(year: 2026, month: 12, day: 6) }

        time.now = december(8, 0)
        await eventually { days.subscriberCount == 1 }
        days.send()
        await eventually { model.counted?.upperBound == DayKey(year: 2026, month: 12, day: 7) }
    }

    @Test("The footer says how much overtime there is, and nothing while it is zero")
    func footer() async throws {
        try await logWeek()
        let time = ManualTimeSource(december(7, 15))
        let days = ManualDayChangeSource()
        let targets = DailyTargetService(stores: stores, calendar: scheduleCalendar)
        // The app's one balance, which the app follows and the footer reads.
        let overtime = OvertimeViewModel(stores: stores, targets: targets, calendar: scheduleCalendar)
        let footer = WorkTargetViewModel(
            stores: stores, targets: targets, days: days, time: time, calendar: scheduleCalendar, overtime: overtime)
        #expect(footer.overtimeText(locale: english) == nil)
        let running = Task {
            async let balance: Void = overtime.run(days: days, time: time)
            async let card: Void = footer.run()
            _ = await (balance, card)
        }
        defer { running.cancel() }

        await eventually { footer.overtimeText(locale: english) != nil }
        #expect(footer.overtimeText(locale: english) == "Overtime −6h")
    }

    @Test("The seed is stored on Return or focus loss; text that isn't a time stores nothing and then gives way")
    func screen() async throws {
        // Without `run()`: its first stored value could arrive after a write and show the old value for a moment.
        let harness = ScheduleHarness()
        let model = harness.model

        model.editingField = .overtimeSeed
        model.overtimeSeedText = "12:30"
        #expect(try await harness.storedSettings == nil)
        await model.commit(.overtimeSeed)
        #expect(try await harness.storedSettings?.overtimeSeed == .minutes(750))
        #expect(model.overtimeTotal == .minutes(750))

        model.overtimeSeedText = "12:3x"
        #expect(model.overtimeSeedIsInvalid)
        await model.commit(.overtimeSeed)
        #expect(model.overtimeSeedText == "12:3x", "kept while the field has focus")
        model.editingField = nil
        await model.commit(.overtimeSeed)
        #expect(model.overtimeSeedText == "12:30")
        #expect(try await harness.storedSettings?.overtimeSeed == .minutes(750))

        model.overtimeSeedText = "-2.5"
        await model.commit(.overtimeSeed)
        #expect(try await harness.storedSettings?.overtimeSeed == .minutes(-150))
        #expect(model.overtimeSeedText == "-2:30")
    }
}
