import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

private let english = Locale(identifier: "en_US_POSIX")

@Suite("Schedule screen (spec schedule criteria 1–3)")
@MainActor
struct ScheduleScreenViewModelTests {
    @Test("With nothing stored the screen shows the defaults and offers nothing to save")
    func defaults() async {
        let harness = ScheduleHarness()
        let running = Task { await harness.model.run() }
        defer { running.cancel() }
        let model = harness.model

        #expect(model.draft == ScheduleDefaults.settings)
        #expect(!model.canSave)
        #expect(!model.hasUnsavedChanges)
        #expect(model.weekdays.first == .monday)
        #expect(model.dailyHours[.monday] == .hours(8))
        #expect(model.dailyHours[.sunday] == .zero)
        #expect(model.daysSummary(locale: english) == "5 days · 8.0h/day avg")
        #expect(model.capacity.weeklyTarget == .hours(40))
        #expect(model.capacity.dailyRest == .minutes(80))
        #expect(model.capacity.nextHoliday == nil)
        #expect(!model.showsPermissionRow)
    }

    @Test("A preset is a draft until Save writes it; Reset Defaults only refills the draft (criterion 2)")
    func draftAndSave() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        var running = Task { await model.run() }
        model.draft.weeklyTarget = .minutes(2_250)

        #expect(model.canSave)
        #expect(model.hasUnsavedChanges)
        #expect(model.announcesPermissionRequest)
        #expect(try await harness.storedSettings == nil)

        running.cancel()
        running = Task { await model.run() }
        defer { running.cancel() }
        // Nothing to wait for: the check is that a restarted run doesn't overwrite the draft.
        try await Task.sleep(for: .milliseconds(50))
        #expect(model.draft.weeklyTarget == .minutes(2_250))

        await model.save()
        #expect(try await harness.storedSettings?.weeklyTarget == .minutes(2_250))
        #expect(!model.hasUnsavedChanges)
        #expect(!model.canSave)
        #expect(harness.reminders.requestCount == 1)
        #expect(model.authorization == .authorized)
        #expect(harness.allowed.count == 1)
        await model.refreshAuthorization()
        #expect(harness.allowed.count == 1)
        #expect(harness.source.requests.isEmpty)

        model.resetDefaults()
        #expect(model.draft.weeklyTarget == .hours(40))
        #expect(model.canSave)
        #expect(try await harness.storedSettings?.weeklyTarget == .minutes(2_250))
    }

    @Test("A stored change reaches the screen only while the draft is untouched")
    func followsTheStore() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        let running = Task { await model.run() }
        defer { running.cancel() }
        var other = ScheduleDefaults.settings
        other.weeklyTarget = .hours(35)

        try await ScheduleRepository.save(other, to: harness.stores.settings)
        await eventually { model.draft.weeklyTarget == .hours(35) }

        model.draft.weeklyTarget = .hours(45)
        other.weeklyTarget = .hours(30)
        try await ScheduleRepository.save(other, to: harness.stores.settings)
        await eventually { model.saved.weeklyTarget == .hours(30) }
        #expect(model.draft.weeklyTarget == .hours(45))
    }

    @Test("Flexible days must add up before Save (criterion 3)")
    func flexible() {
        let model = ScheduleHarness().model
        model.draft.setFlexible(true, firstWeekday: 2)
        for day in [Weekday.monday, .tuesday, .wednesday, .thursday] { model.draft.setHours(.hours(9), for: day) }
        model.draft.setHours(.hours(3), for: .friday)

        #expect(model.daysSummary(locale: english) == "39.0 of 40.0 h · 1.0 h left")
        #expect(!model.canSave)
        #expect(!model.announcesPermissionRequest)
        model.draft.setHours(.hours(5), for: .friday)
        #expect(model.daysSummary(locale: english) == "41.0 of 40.0 h · 1.0 h over")
        model.draft.setHours(.hours(4), for: .friday)
        #expect(model.canSave)
        #expect(model.daysSummary(locale: english) == "5 days · 8.0h/day avg")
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
        let model = ScheduleHarness().model
        model.draft.activeDays = []
        #expect(model.issue == .noActiveDays)
        #expect(!model.canSave)
    }

    @Test("An unreadable stored value shows the defaults and can be replaced")
    func unreadable() async throws {
        let harness = ScheduleHarness()
        try await harness.stores.settings.setValue("nonsense", for: .schedule)
        let model = harness.model
        let running = Task { await model.run() }
        defer { running.cancel() }

        await eventually { model.isStoredUnreadable }
        #expect(model.draft == ScheduleDefaults.settings)
        #expect(model.canSave)
        await model.save()
        #expect(!model.isStoredUnreadable)
        #expect(try await harness.storedSettings == ScheduleDefaults.settings)
    }

    @Test("A failed save keeps the draft and says why")
    func saveFailure() async {
        let fakes = InMemoryStores()
        let harness = ScheduleHarness(
            stores: Stores(
                tags: fakes.tags, entries: fakes.entries, activeSession: fakes.activeSession,
                settings: FailingSettingsStore(failsReads: false), targetOverrides: fakes.targetOverrides,
                holidays: fakes.holidays, daysOff: fakes.daysOff))
        let model = harness.model
        model.draft.weeklyTarget = .hours(35)

        await model.save()

        #expect(model.saveFailure?.hasPrefix("Your changes are still here.") == true)
        #expect(model.hasUnsavedChanges)
        #expect(harness.reminders.requestCount == 0)
    }

    @Test("Refused notifications show the card's row; with automation off nothing is asked (D14)")
    func permission() async {
        let denied = ScheduleHarness(authorization: .denied).model
        await denied.refreshAuthorization()
        #expect(denied.showsPermissionRow)
        denied.draft.automation.isEnabled = false
        #expect(!denied.showsPermissionRow)

        let off = ScheduleHarness()
        off.model.draft.automation.isEnabled = false
        #expect(!off.model.announcesPermissionRequest)
        await off.model.save()
        #expect(off.reminders.requestCount == 0)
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

    @Test("A newly saved country is downloaded and shown for the drafted region")
    func saveFetches() async {
        let harness = ScheduleHarness()
        let model = harness.model
        let holidays = model.holidays
        let running = Task { await model.run() }
        model.selectCountry("DE")
        model.selectSubdivision("DE-BY")
        model.draft.holidays.adjustsQuota = true
        let following = Task { await holidays.follow("DE") }
        defer {
            running.cancel()
            following.cancel()
        }
        await eventually { holidays.followedCountry == "DE" }
        #expect(harness.source.requests.isEmpty)
        #expect(holidays.yearSummary(in: model.draft.holidays.region) == nil)

        await model.save()
        // Both years: the third upcoming holiday is in next year's download.
        await eventually { holidays.lastUpdated != nil && holidays.upcoming(for: model.draft).count == 3 }

        #expect(harness.source.requests.count == 2)
        #expect(holidays.subdivisions == ["DE-BE", "DE-BW", "DE-BY", "DE-MV", "DE-ST"])
        #expect(holidays.yearSummary(in: model.draft.holidays.region) == "3 public holidays in 2026")
        let upcoming = holidays.upcoming(for: model.draft)
        #expect(upcoming.map(\.holiday.name) == ["Christmas Day", "New Year's Day", "Epiphany"])
        #expect(upcoming.allSatisfy { $0.removed == .hours(8) })
        #expect(model.capacity.nextHoliday?.holiday.day == DayKey(year: 2026, month: 12, day: 25))

        model.selectSubdivision("DE-BE")
        #expect(holidays.upcoming(for: model.draft).map(\.holiday.name).contains("Epiphany") == false)
        await model.save()
        #expect(harness.source.requests.count == 2)
    }

    @Test("Choosing a country downloads it at once, so its regions can be picked before Save (D17 e)")
    func chooseDownloads() async throws {
        let harness = ScheduleHarness()
        let model = harness.model
        let holidays = model.holidays
        let running = Task { await model.run() }
        let following = Task { await holidays.follow("DE") }
        defer {
            running.cancel()
            following.cancel()
        }

        await model.chooseCountry("DE")
        await eventually { holidays.subdivisions.contains("DE-BY") }

        #expect(model.draft.holidays.region == HolidayRegion(countryCode: "DE"))
        #expect(model.hasUnsavedChanges)
        #expect(harness.source.requests.count == 2)
        #expect(try await harness.storedSettings == nil)

        model.selectSubdivision("DE-BY")
        await model.save()
        #expect(harness.source.requests.count == 2)

        await model.chooseCountry(nil)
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
        model.selectCountry("DE")
        model.selectSubdivision("DE-BY")
        model.selectCountry("DE")
        #expect(model.draft.holidays.region?.subdivisionCode == "DE-BY")
        model.selectCountry("AT")
        #expect(model.draft.holidays.region == HolidayRegion(countryCode: "AT"))
        model.selectCountry(nil)
        #expect(model.draft.holidays.region == nil)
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
