import ChronoCore
import Foundation
import Observation

/// The Statutory Holidays card: the cached countries and holidays and how the last fetch went (spec schedule
/// D15–D19). It never fetches on its own: only opening the picker, choosing a country and Refresh do.
@MainActor
@Observable
public final class HolidaysViewModel {
    public private(set) var countries: [HolidayCountry] = []
    /// Every cached holiday of `followedCountry`, all regions.
    public private(set) var holidays: [PublicHoliday] = []
    public private(set) var followedCountry: String?
    /// Year → when it was downloaded, for `followedCountry`.
    public private(set) var cachedYears: [Int: Date] = [:]
    public private(set) var status = HolidaySyncStatus.idle

    private static let upcomingCount = 3

    private let stores: Stores
    private let sync: HolidaySync
    private let time: any TimeSource
    private let calendar: Calendar

    init(stores: Stores, sync: HolidaySync, time: any TimeSource, calendar: Calendar) {
        self.stores = stores
        self.sync = sync
        self.time = time
        self.calendar = calendar
    }

    // MARK: Following

    /// Follows the fetch status until cancelled.
    func run() async {
        await loadCountries()
        for await new in await sync.statusUpdates() {
            status = new
            guard new != .fetching else { continue }
            await loadCountries()
            await loadCachedYears()
        }
    }

    /// Follows one country's cached holidays until cancelled; the view restarts it when the stored country changes.
    public func follow(_ countryCode: String?) async {
        if countryCode != followedCountry {
            holidays = []
            cachedYears = [:]
        }
        followedCountry = countryCode
        guard let countryCode else { return }
        do {
            for try await cached in stores.holidays.observeHolidays(countryCode: countryCode) {
                holidays = cached
                await loadCachedYears()
            }
        } catch {
            log(error)
        }
    }

    /// D17 (a).
    public func openCountryPicker() async {
        await sync.loadCountriesIfNeeded()
        await loadCountries()
    }

    /// D17 (b) and (c).
    public func refresh(countryCode: String) async {
        await sync.fetch(countryCode: countryCode)
        await loadCachedYears()
    }

    /// D17 (b) and (e): the current and next year of `countryCode`, unless both are cached already.
    public func downloadIfMissing(countryCode: String) async {
        let cached = (try? await stores.holidays.cachedYears(countryCode: countryCode)) ?? [:]
        let year = currentYear
        guard cached[year] == nil || cached[year + 1] == nil else { return }
        await refresh(countryCode: countryCode)
    }

    private func loadCountries() async {
        do {
            countries = try await stores.holidays.countries()
        } catch {
            log(error)
        }
    }

    private func loadCachedYears() async {
        guard let country = followedCountry else { return }
        do {
            let years = try await stores.holidays.cachedYears(countryCode: country)
            if country == followedCountry { cachedYears = years }
        } catch {
            log(error)
        }
    }

    private func log(_ error: any Error) {
        LogCategory.schedule.logger.error("Holiday card: \(String(describing: error), privacy: .private)")
    }

    // MARK: What is shown

    /// The country's name from the list, else from `locale` (the screen's), else the code itself.
    public func countryName(_ code: String, locale: Locale) -> String {
        countries.first { $0.code == code }?.name ?? locale.localizedString(forRegionCode: code) ?? code
    }

    public func matchingCountries(_ query: String) -> [HolidayCountry] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return countries }
        return countries.filter {
            $0.name.localizedStandardContains(query) || $0.code.localizedCaseInsensitiveContains(query)
        }
    }

    /// The region codes found in the cached data (D15).
    public var subdivisions: [String] { HolidayRules.subdivisions(in: holidays) }

    public func applicable(in region: HolidayRegion?) -> [PublicHoliday] {
        guard let region, region.countryCode == followedCountry else { return [] }
        return HolidayRules.applicable(holidays, in: region)
    }

    private var currentYear: Int { DayKey(time.now, calendar: calendar).year }

    /// "13 public holidays in 2026"; `nil` until that year is cached.
    public func yearSummary(in region: HolidayRegion?) -> String? {
        guard cachedYears[currentYear] != nil else { return nil }
        let count = Set(applicable(in: region).filter { $0.day.year == currentYear }.map(\.day)).count
        return HolidayStrings.count(count, year: currentYear)
    }

    /// The next observed days on working days.
    public func upcoming(for settings: ScheduleSettings) -> [ObservedHoliday] {
        UpcomingHolidays.next(
            Self.upcomingCount, from: DayKey(time.now, calendar: calendar),
            holidays: applicable(in: settings.holidays.region), settings: settings,
            firstWeekday: calendar.firstWeekday)
    }

    public var lastUpdated: Date? { cachedYears.values.max() }
}
