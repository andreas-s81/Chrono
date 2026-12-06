import Synchronization

/// A `HolidaySource` that answers from memory: for tests, previews and the in-memory app, which never goes online.
/// It records every request and can be told to fail.
public final class FakeHolidaySource: HolidaySource {
    public enum Request: Equatable, Sendable {
        case countries
        case holidays(year: Int, countryCode: String)
    }

    private struct State {
        var requests: [Request] = []
        var failure: HolidayFetchError?
    }

    private let state = Mutex(State())
    private let countryList: [HolidayCountry]
    private let calendarOf: @Sendable (Int, String) -> [PublicHoliday]

    public init(
        countries: [HolidayCountry] = FakeHolidaySource.sampleCountries,
        holidays: @escaping @Sendable (Int, String) -> [PublicHoliday] = FakeHolidaySource.sampleHolidays
    ) {
        countryList = countries
        calendarOf = holidays
    }

    public var requests: [Request] { state.withLock(\.requests) }

    /// Makes every following request fail with `error`; `nil` lets them succeed again.
    public func fail(with error: HolidayFetchError?) {
        state.withLock { $0.failure = error }
    }

    public func countries() async throws(HolidayFetchError) -> [HolidayCountry] {
        try record(.countries)
        return countryList
    }

    public func holidays(year: Int, countryCode: String) async throws(HolidayFetchError) -> [PublicHoliday] {
        try record(.holidays(year: year, countryCode: countryCode))
        return calendarOf(year, countryCode)
    }

    private func record(_ request: Request) throws(HolidayFetchError) {
        let failure = state.withLock { state in
            state.requests.append(request)
            return state.failure
        }
        if let failure { throw failure }
    }

    public static let sampleCountries = [
        HolidayCountry(code: "AT", name: "Austria"),
        HolidayCountry(code: "DE", name: "Germany"),
    ]

    /// A few fixed-date holidays: enough to tell nationwide from regional.
    @Sendable public static func sampleHolidays(year: Int, countryCode: String) -> [PublicHoliday] {
        func holiday(_ month: Int, _ day: Int, _ name: String, _ regions: [String]? = nil) -> PublicHoliday {
            PublicHoliday(
                day: DayKey(year: year, month: month, day: day), localName: name, name: name,
                subdivisionCodes: regions)
        }
        let everywhere = [holiday(1, 1, "New Year's Day"), holiday(12, 25, "Christmas Day")]
        guard countryCode == "DE" else { return everywhere }
        return everywhere + [
            holiday(1, 6, "Epiphany", ["DE-BW", "DE-BY", "DE-ST"]), holiday(3, 8, "Women's Day", ["DE-BE", "DE-MV"]),
        ]
    }
}
