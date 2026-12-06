import ChronoCore
import Foundation

/// Decodes and checks the holiday API's answers (spec schedule D16). One bad entry rejects the whole response, so
/// the cache is only ever replaced with data that passed.
enum NagerResponse {
    private struct Country: Decodable {
        let countryCode: String
        let name: String
    }

    private struct Holiday: Decodable {
        let date: String
        let localName: String
        let name: String
        let global: Bool
        let counties: [String]?
        let types: [String]
    }

    private static let nameLength = 1...PublicHoliday.maximumNameLength

    static func countries(from data: Data) throws(HolidayFetchError) -> [HolidayCountry] {
        let countries = try decode([Country].self, from: data)
        var seen: Set<String> = []
        for country in countries {
            guard HolidayRegion.isCountryCode(country.countryCode), nameLength.contains(country.name.count),
                seen.insert(country.countryCode).inserted
            else { throw .invalidResponse }
        }
        return countries.map { HolidayCountry(code: $0.countryCode, name: $0.name) }
    }

    /// The public holidays of `year`; other types (bank, school, optional …) are dropped.
    static func holidays(from data: Data, year: Int) throws(HolidayFetchError) -> [PublicHoliday] {
        var holidays: [PublicHoliday] = []
        for entry in try decode([Holiday].self, from: data) {
            guard let day = DayKey(entry.date), day.year == year, nameLength.contains(entry.name.count),
                nameLength.contains(entry.localName.count),
                (entry.counties ?? []).allSatisfy(HolidayRegion.isSubdivisionCode)
            else { throw .invalidResponse }
            guard entry.types.contains(NagerAPI.publicType) else { continue }
            // Not nationwide and no region listed: it applies nowhere, so the list stays empty rather than `nil`.
            let codes = entry.global ? nil : entry.counties ?? []
            holidays.append(
                PublicHoliday(day: day, localName: entry.localName, name: entry.name, subdivisionCodes: codes))
        }
        return holidays
    }

    private static func decode<Value: Decodable>(_ type: Value.Type, from data: Data) throws(HolidayFetchError) -> Value
    {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw .invalidResponse
        }
    }
}
