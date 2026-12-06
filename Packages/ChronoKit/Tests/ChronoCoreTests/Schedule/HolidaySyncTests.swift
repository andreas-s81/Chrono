import ChronoCore
import Foundation
import Synchronization
import Testing

/// Holds every request until `open()`, to make two of them overlap.
private final class GatedHolidaySource: HolidaySource {
    private let gate = AsyncStream<Void>.makeStream()
    private let started = Mutex(0)
    let inner = FakeHolidaySource()

    var startedCount: Int { started.withLock(\.self) }

    func open() { gate.continuation.finish() }

    private func wait() async {
        started.withLock { $0 += 1 }
        for await _ in gate.stream {}
    }

    func countries() async throws(HolidayFetchError) -> [HolidayCountry] {
        await wait()
        return try await inner.countries()
    }

    func holidays(year: Int, countryCode: String) async throws(HolidayFetchError) -> [PublicHoliday] {
        await wait()
        return try await inner.holidays(year: year, countryCode: countryCode)
    }
}

@Suite("HolidaySync (spec schedule D17, criterion 9)")
struct HolidaySyncTests {
    private let stores = InMemoryStores().stores
    private let source = FakeHolidaySource()
    private let time = ManualTimeSource(monday(9))

    private var sync: HolidaySync { HolidaySync(source: source, stores: stores, time: time, calendar: berlin) }

    private func saveRegion(_ country: String?) async throws {
        let value = settings { $0.holidays.region = country.map { HolidayRegion(countryCode: $0) } }
        try await ScheduleRepository.save(value, to: stores.settings)
    }

    @Test("The country list is fetched once, then served from the cache (a)")
    func countries() async throws {
        let sync = sync
        await sync.loadCountriesIfNeeded()
        await sync.loadCountriesIfNeeded()

        #expect(source.requests == [.countries])
        #expect(try await stores.holidays.countries().map(\.code) == ["AT", "DE"])
    }

    @Test("A saved country or a Refresh fetches this year and the next (b, c)")
    func fetch() async throws {
        await sync.fetch(countryCode: "DE")

        #expect(
            Set(source.requests.map(String.init(describing:)))
                == Set(
                    [2026, 2027].map {
                        String(describing: FakeHolidaySource.Request.holidays(year: $0, countryCode: "DE"))
                    }))
        #expect(try await stores.holidays.cachedYears(countryCode: "DE").keys.sorted() == [2026, 2027])
        await sync.fetch(countryCode: "not a code")
        #expect(source.requests.count == 2)
    }

    @Test("A failure keeps the cache and is reported until a fetch succeeds")
    func failure() async throws {
        let sync = sync
        var statuses = await sync.statusUpdates().makeAsyncIterator()
        #expect(await statuses.next() == .idle)
        await sync.fetch(countryCode: "DE")
        let cached = try await stores.holidays.holidays(countryCode: "DE", years: 2026...2027)

        source.fail(with: .offline)
        await sync.fetch(countryCode: "DE")
        #expect(try await stores.holidays.holidays(countryCode: "DE", years: 2026...2027) == cached)
        var latest = await sync.statusUpdates().makeAsyncIterator()
        #expect(await latest.next() == .failed)

        source.fail(with: nil)
        await sync.fetch(countryCode: "DE")
        var recovered = await sync.statusUpdates().makeAsyncIterator()
        #expect(await recovered.next() == .idle)
    }

    @Test("Two requests for the same year at once share one fetch")
    func sharedFetch() async throws {
        let gated = GatedHolidaySource()
        let sync = HolidaySync(source: gated, stores: stores, time: time, calendar: berlin)
        async let first: Void = sync.fetch(countryCode: "DE")
        await eventually { gated.startedCount == 2 }
        async let second: Void = sync.fetch(countryCode: "DE")
        var statuses = await sync.statusUpdates().makeAsyncIterator()
        #expect(await statuses.next() == .fetching)
        try await Task.sleep(for: .milliseconds(50))
        gated.open()
        _ = await (first, second)

        #expect(gated.startedCount == 2)
        #expect(gated.inner.requests.count == 2)
    }

    @Test("The daily check fetches a missing year once a day (d)")
    func dailyCheck() async throws {
        try await saveRegion("DE")
        try await stores.holidays.replaceHolidays([], countryCode: "DE", year: 2026, fetchedAt: time.now)
        let sync = sync
        source.fail(with: .offline)

        await sync.dailyCheck()
        await sync.dailyCheck()
        #expect(source.requests == [.holidays(year: 2027, countryCode: "DE")])

        source.fail(with: nil)
        time.now = monday(9).addingTimeInterval(86_400)
        await sync.dailyCheck()
        await sync.dailyCheck()
        #expect(source.requests.count == 2)
        #expect(try await stores.holidays.cachedYears(countryCode: "DE").keys.sorted() == [2026, 2027])
    }

    @Test("Nothing is fetched without a country")
    func noRegion() async throws {
        try await saveRegion(nil)
        await sync.dailyCheck()

        #expect(source.requests.isEmpty)
    }
}

@Suite("ScheduleRepository and DailyTargetService (criterion 4)")
struct DailyTargetServiceTests {
    private let stores = InMemoryStores().stores
    private var service: DailyTargetService { DailyTargetService(stores: stores, calendar: berlin) }
    private let wednesday = day(12, 9)

    private func save(_ change: (inout ScheduleSettings) -> Void) async throws {
        try await ScheduleRepository.save(settings(change), to: stores.settings)
    }

    @Test("Nothing stored reads as the defaults; a broken value too, flagged and kept")
    func loading() async throws {
        #expect(
            await ScheduleRepository.load(from: stores.settings) == LoadedSchedule(settings: ScheduleDefaults.settings))

        for broken in [#"{"activeDays":["funday"]}"#, #""text""#] {
            let raw = try JSONDecoder().decode(JSONValue.self, from: Data(broken.utf8))
            try await stores.settings.setValue(raw, for: .schedule)
            let loaded = await ScheduleRepository.load(from: stores.settings)
            #expect(loaded.isUnreadable)
            #expect(loaded.settings == ScheduleDefaults.settings)
            #expect(try await stores.settings.value(JSONValue.self, for: .schedule) == raw)
        }
    }

    @Test("A stored value that breaks a rule is unusable; saving it is refused")
    func invalid() async throws {
        let invalid = settings { $0.activeDays = [] }
        try await stores.settings.setValue(invalid, for: .schedule)
        #expect(await ScheduleRepository.load(from: stores.settings).isUnreadable)
        await #expect(throws: ScheduleValidationError.noActiveDays) {
            try await ScheduleRepository.save(invalid, to: stores.settings)
        }
    }

    @Test("Targets combine settings, cached holidays of the region and overrides")
    func targets() async throws {
        try await save {
            $0.holidays = HolidaySettings(region: HolidayRegion(countryCode: "DE"), adjustsQuota: true)
        }
        try await stores.holidays.replaceHolidays(
            [holiday(wednesday), holiday(day(12, 10), "Elsewhere", regions: ["DE-BY"])], countryCode: "DE", year: 2026,
            fetchedAt: monday(9))

        #expect(try await service.target(on: wednesday) == .zero)
        #expect(try await service.target(on: day(12, 10)) == .hours(8))
        #expect(try await service.weeklyTarget(containing: monday(9)) == .hours(32))
        try await stores.targetOverrides.setOverride(.hours(6), for: wednesday)
        #expect(try await service.target(on: wednesday) == .hours(6))
        #expect(try await service.weeklyTarget(containing: monday(9)) == .hours(38))
        try await stores.targetOverrides.setOverride(nil, for: wednesday)
        #expect(try await service.target(on: wednesday) == .zero)
        #expect(try await service.targets(in: day(12, 1)...day(12, 31)).count == 31)
    }

    @Test("Observed targets follow a save, an override and a holiday fetch")
    func observation() async throws {
        var values = service.observeTargets(in: wednesday...wednesday).makeAsyncIterator()
        #expect(try await values.next() == [wednesday: .hours(8)])

        try await save { $0.weeklyTarget = .minutes(2_250) }
        #expect(try await values.next() == [wednesday: .minutes(450)])

        try await stores.targetOverrides.setOverride(.hours(2), for: wednesday)
        #expect(try await values.next() == [wednesday: .hours(2)])
        try await stores.targetOverrides.setOverride(nil, for: wednesday)
        #expect(try await values.next() == [wednesday: .minutes(450)])

        try await save {
            $0.holidays = HolidaySettings(region: HolidayRegion(countryCode: "DE"), adjustsQuota: true)
        }
        #expect(try await values.next() == [wednesday: .hours(8)])
        try await stores.holidays.replaceHolidays(
            [holiday(wednesday)], countryCode: "DE", year: 2026, fetchedAt: monday(9))
        #expect(try await values.next() == [wednesday: .zero])
    }
}

/// Any JSON, to plant values the schedule can't read.
private enum JSONValue: Codable, Sendable, Equatable {
    case text(String)
    case object([String: [String]])

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let text = try? container.decode(String.self) {
            self = .text(text)
        } else {
            self = .object(try container.decode([String: [String]].self))
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .text(let text): try container.encode(text)
        case .object(let object): try container.encode(object)
        }
    }
}
