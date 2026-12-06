import Foundation

/// The local holiday cache (spec schedule D18): reference data, stored unfiltered so the region can change offline.
public protocol HolidayStore: Sendable {
    /// The cached country list, sorted by name.
    func countries() async throws -> [HolidayCountry]
    /// Throws `.invalidHolidayData`.
    func replaceCountries(_ countries: [HolidayCountry]) async throws
    /// The cached holidays of those years, sorted by day, then name.
    func holidays(countryCode: String, years: ClosedRange<Int>) async throws -> [PublicHoliday]
    /// Replaces one country-year in a single transaction. Throws `.invalidHolidayData`, changing nothing.
    func replaceHolidays(_ holidays: [PublicHoliday], countryCode: String, year: Int, fetchedAt: Date) async throws
    /// The years cached for a country, with when each was fetched.
    func cachedYears(countryCode: String) async throws -> [Int: Date]
    /// Emits all cached holidays of a country immediately, then after every change to them.
    func observeHolidays(countryCode: String) -> AsyncThrowingStream<[PublicHoliday], any Error>
}

/// Shared rules every `HolidayStore` applies.
public enum HolidayStoreRules {
    private static let nameLength = 1...PublicHoliday.maximumNameLength

    /// Whether a country or holiday name has an allowed length, counted in Unicode code points as SQLite's
    /// `length()` counts them, so a name accepted here is never refused by the table's `CHECK`.
    public static func isValidName(_ name: String) -> Bool {
        nameLength.contains(name.unicodeScalars.count)
    }

    public static func validate(_ countries: [HolidayCountry]) throws(PersistenceError) {
        guard Set(countries.map(\.code)).count == countries.count,
            countries.allSatisfy({ HolidayRegion.isCountryCode($0.code) && isValidName($0.name) })
        else { throw .invalidHolidayData }
    }

    public static func validate(_ holidays: [PublicHoliday], countryCode: String) throws(PersistenceError) {
        guard HolidayRegion.isCountryCode(countryCode),
            holidays.allSatisfy({ isValidName($0.name) && isValidName($0.localName) })
        else { throw .invalidHolidayData }
    }

    public static func sorted(_ holidays: [PublicHoliday]) -> [PublicHoliday] {
        holidays.sorted { ($0.day, $0.name) < ($1.day, $1.name) }
    }

    public static func sorted(_ countries: [HolidayCountry]) -> [HolidayCountry] {
        countries.sorted { ($0.name, $0.code) < ($1.name, $1.code) }
    }
}
