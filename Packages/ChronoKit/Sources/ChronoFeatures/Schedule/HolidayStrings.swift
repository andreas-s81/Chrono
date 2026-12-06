import ChronoCore
import Foundation

/// The text of the Statutory Holidays card.
enum HolidayStrings {
    static var title: String { String(localized: "Statutory Holidays", bundle: .module) }
    static var subtitle: String { String(localized: "Public non-working days by region", bundle: .module) }
    static var country: String { String(localized: "Country", bundle: .module) }
    static var noCountry: String { String(localized: "No holidays", bundle: .module) }
    static var chooseCountry: String { String(localized: "Choose a country", bundle: .module) }
    static var searchCountries: String { String(localized: "Search countries", bundle: .module) }
    static var loadingCountries: String { String(localized: "Loading countries…", bundle: .module) }
    static var countriesUnavailable: String { String(localized: "Couldn't load the countries", bundle: .module) }
    static var region: String { String(localized: "Region", bundle: .module) }
    static var wholeCountry: String { String(localized: "Whole country", bundle: .module) }
    static var adjustQuota: String { String(localized: "Adjust weekly quota for holidays", bundle: .module) }
    static func adjustDetail(_ average: Duration, locale: Locale) -> String {
        let amount = ScheduleStrings.decimal(average, locale: locale)
        return String(localized: "Reduces weekly capacity by \(amount) per observed holiday.", bundle: .module)
    }
    static var upcoming: String { String(localized: "Upcoming Observed Days", bundle: .module) }
    static var noUpcoming: String { String(localized: "No upcoming holidays on working days", bundle: .module) }
    static func removed(_ date: String, _ amount: Duration, locale: Locale) -> String {
        SharedStrings.reduced(date, by: ScheduleStrings.decimal(amount, locale: locale))
    }
    static func updated(_ date: String) -> String { String(localized: "Updated \(date)", bundle: .module) }
    static var refresh: String { String(localized: "Refresh", bundle: .module) }
    static var retry: String { String(localized: "Retry", bundle: .module) }
    static var updating: String { String(localized: "Updating holidays…", bundle: .module) }
    static var updateFailed: String { String(localized: "Couldn't update holidays", bundle: .module) }
    static func updateFailed(lastUpdated date: String) -> String {
        String(localized: "Couldn't update holidays · Last updated \(date)", bundle: .module)
    }
    static var saveToDownload: String { String(localized: "Save to download the holidays", bundle: .module) }
    static var notDownloaded: String { String(localized: "Holidays not downloaded yet", bundle: .module) }
    static var credit: String { String(localized: "Holiday data: Nager.Date", bundle: .module) }
    static func yearRange(_ first: String, _ last: String) -> String {
        String(localized: "\(first)–\(last)", bundle: .module)
    }
    static func count(_ count: Int, year: Int) -> String {
        let holidays = String(localized: "\(count) public holidays", bundle: .module)
        return String(localized: "\(holidays) in \(String(year))", bundle: .module)
    }
    static func named(_ name: String, _ code: String) -> String {
        String(localized: "\(name) (\(code))", bundle: .module)
    }

    /// Region names exist for Germany's states (D19); other codes are shown as they are.
    static func regionName(_ code: String) -> String {
        germanStates[code].map { named($0, code) } ?? code
    }

    private static var germanStates: [String: String] {
        [
            "DE-BB": String(localized: "Brandenburg", bundle: .module),
            "DE-BE": String(localized: "Berlin", bundle: .module),
            "DE-BW": String(localized: "Baden-Württemberg", bundle: .module),
            "DE-BY": String(localized: "Bavaria", bundle: .module),
            "DE-HB": String(localized: "Bremen", bundle: .module),
            "DE-HE": String(localized: "Hesse", bundle: .module),
            "DE-HH": String(localized: "Hamburg", bundle: .module),
            "DE-MV": String(localized: "Mecklenburg-Western Pomerania", bundle: .module),
            "DE-NI": String(localized: "Lower Saxony", bundle: .module),
            "DE-NW": String(localized: "North Rhine-Westphalia", bundle: .module),
            "DE-RP": String(localized: "Rhineland-Palatinate", bundle: .module),
            "DE-SH": String(localized: "Schleswig-Holstein", bundle: .module),
            "DE-SL": String(localized: "Saarland", bundle: .module),
            "DE-SN": String(localized: "Saxony", bundle: .module),
            "DE-ST": String(localized: "Saxony-Anhalt", bundle: .module),
            "DE-TH": String(localized: "Thuringia", bundle: .module),
        ]
    }
}
