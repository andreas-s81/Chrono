import ChronoCore
import Foundation
import Testing

private func day(_ month: Int, _ day: Int, year: Int = 2026) -> DayKey { DayKey(year: year, month: month, day: day) }

private func holiday(_ key: DayKey, _ name: String, regions: [String]? = nil) -> PublicHoliday {
    PublicHoliday(day: key, localName: "\(name) (local)", name: name, subdivisionCodes: regions)
}

private let december = day(12, 1)...day(12, 31)

@Suite("TargetOverrideStore contract (spec schedule D20)")
struct TargetOverrideStoreContractTests {
    @Test("Overrides are set, replaced, removed and read by range", arguments: StoreKind.allCases)
    func crud(kind: StoreKind) async throws {
        let store = try kind.makeStores().targetOverrides
        try await store.setOverride(.hours(6), for: day(12, 9))
        try await store.setOverride(.hours(4), for: day(12, 9))
        try await store.setOverride(.zero, for: day(12, 10))
        try await store.setOverride(.hours(2), for: day(1, 5, year: 2027))

        #expect(try await store.overrides(in: december) == [day(12, 9): .hours(4), day(12, 10): .zero])
        try await store.setOverride(nil, for: day(12, 9))
        try await store.setOverride(nil, for: day(12, 24))
        #expect(try await store.overrides(in: december) == [day(12, 10): .zero])
    }

    @Test("Outside 0–16 h or with a fraction of a second is refused", arguments: StoreKind.allCases)
    func validation(kind: StoreKind) async throws {
        let store = try kind.makeStores().targetOverrides
        for bad: Duration in [.seconds(-1), .hours(16) + .seconds(1), .milliseconds(1_500)] {
            await #expect(throws: PersistenceError.invalidTargetOverride) {
                try await store.setOverride(bad, for: day(12, 9))
            }
        }
        try await store.setOverride(.hours(16), for: day(12, 9))
        #expect(try await store.overrides(in: december) == [day(12, 9): .hours(16)])
    }

    @Test("Changes are observed", arguments: StoreKind.allCases)
    func observation(kind: StoreKind) async throws {
        let store = try kind.makeStores().targetOverrides
        var values = store.observeOverrides(in: december).makeAsyncIterator()
        #expect(try await nextValue(of: &values) == [:])

        try await store.setOverride(.hours(6), for: day(12, 9))
        #expect(try await nextValue(of: &values) == [day(12, 9): .hours(6)])
    }
}

@Suite("HolidayStore contract (spec schedule D18)")
struct HolidayStoreContractTests {
    private let germany = [
        holiday(day(12, 25), "Christmas Day"),
        holiday(day(1, 6), "Epiphany", regions: ["DE-BW", "DE-BY"]),
    ]

    @Test("The country list is replaced as a whole and read sorted by name", arguments: StoreKind.allCases)
    func countries(kind: StoreKind) async throws {
        let store = try kind.makeStores().holidays
        #expect(try await store.countries().isEmpty)
        try await store.replaceCountries([HolidayCountry(code: "FR", name: "France")])
        try await store.replaceCountries([
            HolidayCountry(code: "DE", name: "Germany"), HolidayCountry(code: "AT", name: "Austria"),
        ])

        #expect(try await store.countries().map(\.code) == ["AT", "DE"])
    }

    @Test("A country-year is replaced alone and read by year, sorted by day", arguments: StoreKind.allCases)
    func replaceYear(kind: StoreKind) async throws {
        let store = try kind.makeStores().holidays
        let fetched = Date.testReference
        try await store.replaceHolidays(germany, countryCode: "DE", year: 2026, fetchedAt: fetched)
        try await store.replaceHolidays(
            [holiday(day(1, 1, year: 2027), "New Year")], countryCode: "DE", year: 2027, fetchedAt: fetched)
        try await store.replaceHolidays(
            [holiday(day(5, 1), "Labour Day")], countryCode: "AT", year: 2026, fetchedAt: fetched)

        let both = try await store.holidays(countryCode: "DE", years: 2026...2027)
        #expect(both.map(\.name) == ["Epiphany", "Christmas Day", "New Year"])
        #expect(both.first?.subdivisionCodes == ["DE-BW", "DE-BY"])
        #expect(both.first?.localName == "Epiphany (local)")
        #expect(both.last?.subdivisionCodes == nil)

        let later = fetched.addingTimeInterval(60)
        try await store.replaceHolidays(
            [holiday(day(10, 3), "Unity Day")], countryCode: "DE", year: 2026, fetchedAt: later)
        #expect(try await store.holidays(countryCode: "DE", years: 2026...2026).map(\.name) == ["Unity Day"])
        #expect(try await store.holidays(countryCode: "DE", years: 2027...2027).count == 1)
        #expect(try await store.cachedYears(countryCode: "DE") == [2026: later, 2027: fetched])
        #expect(try await store.cachedYears(countryCode: "FR").isEmpty)
    }

    @Test("A year with no holidays still counts as fetched", arguments: StoreKind.allCases)
    func emptyYear(kind: StoreKind) async throws {
        let store = try kind.makeStores().holidays
        try await store.replaceHolidays([], countryCode: "DE", year: 2026, fetchedAt: .testReference)

        #expect(try await store.cachedYears(countryCode: "DE") == [2026: .testReference])
    }

    @Test("Bad data is refused and the cache stays", arguments: StoreKind.allCases)
    func validation(kind: StoreKind) async throws {
        let store = try kind.makeStores().holidays
        try await store.replaceHolidays(germany, countryCode: "DE", year: 2026, fetchedAt: .testReference)
        let long = String(repeating: "x", count: PublicHoliday.maximumNameLength + 1)

        for bad in [[holiday(day(1, 1), "")], [PublicHoliday(day: day(1, 1), localName: long, name: "ok")]] {
            await #expect(throws: PersistenceError.invalidHolidayData) {
                try await store.replaceHolidays(bad, countryCode: "DE", year: 2026, fetchedAt: .testReference)
            }
        }
        await #expect(throws: PersistenceError.invalidHolidayData) {
            try await store.replaceHolidays([], countryCode: "Germany", year: 2026, fetchedAt: .testReference)
        }
        for bad in [
            [HolidayCountry(code: "de", name: "x")], [HolidayCountry(code: "DE", name: "")],
            [HolidayCountry(code: "DE", name: "a"), HolidayCountry(code: "DE", name: "b")],
        ] {
            await #expect(throws: PersistenceError.invalidHolidayData) { try await store.replaceCountries(bad) }
        }
        #expect(try await store.holidays(countryCode: "DE", years: 2026...2026).count == 2)
    }

    @Test("A country's holidays are observed", arguments: StoreKind.allCases)
    func observation(kind: StoreKind) async throws {
        let store = try kind.makeStores().holidays
        var values = store.observeHolidays(countryCode: "DE").makeAsyncIterator()
        #expect(try await nextValue(of: &values) == [])

        try await store.replaceHolidays(germany, countryCode: "DE", year: 2026, fetchedAt: .testReference)
        #expect(try await nextValue(of: &values)?.map(\.name) == ["Epiphany", "Christmas Day"])
    }
}
