import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

private let british = Locale(identifier: "en_GB")

@Suite("Settings screen (spec schedule D1, criteria 1–2)")
@MainActor
struct ScheduleScreenViewModelTests {
    @Test("With nothing stored the screen shows the defaults and the workweek in one line")
    func defaults() async {
        let harness = ScheduleHarness()
        let running = Task { await harness.model.run() }
        defer { running.cancel() }
        let model = harness.model

        #expect(model.settings == ScheduleDefaults.settings)
        #expect(model.weekdays.first == .monday)
        #expect(model.dailyHours[.monday] == .hours(8))
        #expect(model.dailyHours[.sunday] == .zero)
        #expect(model.workweekLine(locale: british) == "Mon–Fri · 40.0h/week (8.0h/day even) · Core 9:00–17:30")
        #expect(model.capacity.weeklyTarget == .hours(40))
        #expect(model.capacity.dailyRest == .minutes(80))
        #expect(model.capacity.nextHoliday == nil)
        #expect(!model.showsPermissionRow)
    }

    @Test("Days that aren't a run are listed; Flexible says so")
    func workweekLine() async {
        let model = ScheduleHarness().model
        await model.apply {
            $0.activeDays = [.monday, .wednesday, .friday]
            $0.weeklyTarget = .hours(24)
            $0.setFlexible(true, firstWeekday: 2)
        }
        #expect(model.workweekLine(locale: british) == "Mon, Wed, Fri · 24.0h/week (flexible) · Core 9:00–17:30")
    }

    @Test("An instant change writes once at once and asks for notifications the first time (D1, D14)")
    func instantChange() async throws {
        // Without `run()`: its first stored value could arrive after the write and show the old value for a moment.
        let harness = ScheduleHarness()
        let model = harness.model

        await model.apply { $0.automation.idleThreshold = .ten }
        #expect(model.settings.automation.idleThreshold == .ten)
        #expect(try await harness.storedSettings?.automation.idleThreshold == .ten)
        #expect(harness.reminders.requestCount == 1)
        #expect(model.authorization == .authorized)

        await model.apply { $0.automation.rhythm = .pomodoro }
        #expect(try await harness.storedSettings?.automation.rhythm == .pomodoro)
        #expect(try await harness.storedSettings?.automation.idleThreshold == .ten)
        #expect(harness.reminders.requestCount == 1)
        #expect(harness.source.requests.isEmpty)
    }

    @Test("Changes made at the same time are all kept: each starts from the one before")
    func changesInARow() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        async let idle: Void = model.apply { $0.automation.idleThreshold = .thirty }
        async let rhythm: Void = model.apply { $0.automation.rhythm = .deepSprint }
        async let title: Void = model.apply { $0.defaultTitle = "Focus" }
        _ = await (idle, rhythm, title)

        let stored = try #require(try await harness.storedSettings)
        #expect(stored.automation.idleThreshold == .thirty)
        #expect(stored.automation.rhythm == .deepSprint)
        #expect(stored.defaultTitle == "Focus")
    }

    @Test("A stored change from elsewhere is shown")
    func followsTheStore() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        let running = Task { await model.run() }
        defer { running.cancel() }
        var other = ScheduleDefaults.settings
        other.weeklyTarget = .hours(35)

        try await ScheduleRepository.save(other, to: harness.stores.settings)

        await eventually { model.settings.weeklyTarget == .hours(35) }
    }

    @Test("Reset Defaults writes the defaults in one write and keeps the existing overtime (D1)")
    func reset() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        await model.apply {
            $0.weeklyTarget = .hours(35)
            $0.overtimeSeed = .minutes(37 * 60 + 20)
        }

        await model.resetDefaults()

        var expected = ScheduleDefaults.settings
        expected.overtimeSeed = .minutes(37 * 60 + 20)
        #expect(try await harness.storedSettings == expected)
        #expect(model.settings == expected)
    }

    @Test("Every rule has its own message")
    func issues() {
        let errors: [ScheduleValidationError] = [
            .noActiveDays, .weeklyTargetOutOfRange, .dailyTargetOutOfRange(.monday),
            .flexibleSumMismatch(difference: .hours(1)), .flexibleDayNotActive(.monday), .invalidCoreWindow,
            .lunchOutOfRange, .invalidRegion,
        ]
        let messages = errors.map { ScheduleStrings.issue($0, calendar: scheduleCalendar) }

        #expect(Set(messages).count == errors.count)
        #expect(messages[2] == "Monday must have between 0.5 and 16 hours.")
    }

    @Test("An unreadable stored value shows the defaults and the first change replaces it")
    func unreadable() async throws {
        let harness = ScheduleHarness()
        try await harness.stores.settings.setValue("nonsense", for: .schedule)
        let model = harness.model
        let running = Task { await model.run() }
        defer { running.cancel() }

        await eventually { model.isStoredUnreadable }
        #expect(model.settings == ScheduleDefaults.settings)
        await model.apply { $0.automation.rhythm = .pomodoro }
        #expect(!model.isStoredUnreadable)
        var expected = ScheduleDefaults.settings
        expected.automation.rhythm = .pomodoro
        #expect(try await harness.storedSettings == expected)
    }

    @Test("A failed change says why, and the control returns to the stored value")
    func failure() async {
        let fakes = InMemoryStores()
        let harness = ScheduleHarness(
            stores: Stores(
                tags: fakes.tags, entries: fakes.entries, activeSession: fakes.activeSession,
                settings: FailingSettingsStore(failsReads: false), targetOverrides: fakes.targetOverrides,
                holidays: fakes.holidays, daysOff: fakes.daysOff))
        let model = harness.model

        await model.apply { $0.automation.rhythm = .pomodoro }

        #expect(model.failure?.hasPrefix("The change wasn't saved.") == true)
        #expect(model.settings.automation.rhythm == .standard)
        #expect(harness.reminders.requestCount == 0)
    }

    @Test("Refused notifications show the card's row; with automation off nothing is asked (D14)")
    func permission() async {
        let denied = ScheduleHarness(authorization: .denied).model
        await denied.refreshAuthorization()
        #expect(denied.showsPermissionRow)
        await denied.apply { $0.automation.isEnabled = false }
        #expect(!denied.showsPermissionRow)

        let off = ScheduleHarness()
        await off.model.apply { $0.automation.isEnabled = false }
        #expect(off.reminders.requestCount == 0)
    }

    @Test("The default title is stored when typing is done, not per keystroke (D24)")
    func defaultTitle() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        model.editingField = .defaultTitle
        model.defaultTitleText = "Deep work"
        #expect(try await harness.storedSettings == nil)

        await model.commit(.defaultTitle)

        #expect(try await harness.storedSettings?.defaultTitle == "Deep work")
        model.defaultTitleText = String(repeating: "x", count: TimeEntry.maximumTitleLength + 5)
        #expect(model.defaultTitleText.count == TimeEntry.maximumTitleLength)
    }
}

@Suite("Holiday card (spec schedule D15–D19, criterion 9)")
@MainActor
struct HolidaysViewModelTests {
    @Test("Opening the picker loads the countries once; searching narrows them")
    func countries() async {
        let harness = ScheduleHarness()
        let holidays = harness.model.holidays

        await holidays.openCountryPicker()
        await holidays.openCountryPicker()

        #expect(holidays.countries.map(\.name) == ["Austria", "Germany"])
        #expect(harness.source.requests == [.countries])
        #expect(holidays.matchingCountries("ger").map(\.code) == ["DE"])
        #expect(holidays.matchingCountries("at").map(\.code) == ["AT"])
        #expect(holidays.matchingCountries(" ").count == 2)
        #expect(holidays.countryName("DE", locale: Locale(identifier: "en_US")) == "Germany")
    }

    @Test("Choosing a country stores it and downloads it; a region is stored as chosen (D17 b)")
    func chooseStoresAndFetches() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        let holidays = model.holidays
        // A stored value the screen shows once `run()` has read it, so no older read can arrive after a write.
        var start = ScheduleDefaults.settings
        start.automation.idleThreshold = .ten
        try await ScheduleRepository.save(start, to: harness.stores.settings)
        let running = Task { await model.run() }
        let following = Task { await holidays.follow("DE") }
        defer {
            running.cancel()
            following.cancel()
        }
        await eventually { model.settings == start }

        await model.chooseCountry("DE")
        #expect(try await harness.storedSettings?.holidays.region == HolidayRegion(countryCode: "DE"))
        // Both years: the third upcoming holiday is in next year's download.
        await eventually { holidays.subdivisions.contains("DE-BY") }
        #expect(harness.source.requests.count == 2)

        await model.chooseSubdivision("DE-BY")
        await model.apply { $0.holidays.adjustsQuota = true }
        await eventually { holidays.lastUpdated != nil && holidays.upcoming(for: model.settings).count == 3 }
        #expect(try await harness.storedSettings?.holidays.region?.subdivisionCode == "DE-BY")
        #expect(holidays.subdivisions == ["DE-BE", "DE-BW", "DE-BY", "DE-MV", "DE-ST"])
        #expect(holidays.yearSummary(in: model.settings.holidays.region) == "3 public holidays in 2026")
        let upcoming = holidays.upcoming(for: model.settings)
        #expect(upcoming.map(\.holiday.name) == ["Christmas Day", "New Year's Day", "Epiphany"])
        #expect(upcoming.allSatisfy { $0.removed == .hours(8) })
        #expect(model.capacity.nextHoliday?.holiday.day == DayKey(year: 2026, month: 12, day: 25))

        await model.chooseSubdivision("DE-BE")
        #expect(holidays.upcoming(for: model.settings).map(\.holiday.name).contains("Epiphany") == false)
        await model.chooseCountry("DE")
        #expect(model.settings.holidays.region?.subdivisionCode == "DE-BE", "the same country keeps the region")
        await model.chooseCountry(nil)
        #expect(try await harness.storedSettings?.holidays.region == nil)
        #expect(harness.source.requests.count == 2)
    }

    @Test("A failed refresh is shown while the cache stays")
    func failure() async {
        let harness = ScheduleHarness()
        let model = harness.model
        let holidays = model.holidays
        let running = Task { await model.run() }
        let following = Task { await holidays.follow("DE") }
        defer {
            running.cancel()
            following.cancel()
        }
        await eventually { holidays.followedCountry == "DE" }
        await holidays.refresh(countryCode: "DE")
        await eventually { holidays.holidays.count == 8 }
        let cached = holidays.holidays

        harness.source.fail(with: .offline)
        await holidays.refresh(countryCode: "DE")

        await eventually { holidays.status == .failed }
        #expect(holidays.holidays == cached)
        #expect(holidays.lastUpdated == december(7))
    }

    @Test("Another country drops the region and what was shown")
    func switching() async {
        let model = ScheduleHarness().model
        await model.chooseCountry("DE")
        await model.chooseSubdivision("DE-BY")
        await model.chooseCountry("AT")
        #expect(model.settings.holidays.region == HolidayRegion(countryCode: "AT"))
        await model.chooseCountry(nil)
        #expect(model.settings.holidays.region == nil)
        #expect(model.holidays.applicable(in: nil).isEmpty)
        await model.holidays.follow(nil)
        #expect(model.holidays.holidays.isEmpty)
    }

    @Test("German states have names; other codes stay as they are (D19)")
    func regionNames() {
        #expect(HolidayStrings.regionName("DE-BY") == "Bavaria (DE-BY)")
        #expect(HolidayStrings.regionName("AT-9") == "AT-9")
        let codes = [
            "BB", "BE", "BW", "BY", "HB", "HE", "HH", "MV", "NI", "NW", "RP", "SH", "SL", "SN", "ST", "TH",
        ]
        #expect(codes.allSatisfy { HolidayStrings.regionName("DE-\($0)") != "DE-\($0)" })
    }
}
