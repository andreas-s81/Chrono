import Foundation

/// What the holiday card shows about fetching.
public enum HolidaySyncStatus: Equatable, Sendable {
    case idle
    case fetching
    /// The last fetch failed; the cache is unchanged.
    case failed
}

/// The only caller of `HolidaySource`: performs the fetches of spec schedule D17 and writes the cache. A failed
/// fetch leaves the cache as it was. Concurrent requests for the same data share one fetch.
public actor HolidaySync {
    private enum Request: Hashable {
        case countries
        case year(Int, countryCode: String)
    }

    private let source: any HolidaySource
    private let stores: Stores
    private let time: any TimeSource
    private let calendar: Calendar
    private let logger = LogCategory.schedule.logger
    private var inFlight: [Request: Task<Bool, Never>] = [:]
    private var runningBatches = 0
    private var failed = false
    private var status = HolidaySyncStatus.idle
    private var subscribers: [UUID: AsyncStream<HolidaySyncStatus>.Continuation] = [:]

    public init(source: any HolidaySource, stores: Stores, time: any TimeSource, calendar: Calendar) {
        self.source = source
        self.stores = stores
        self.time = time
        self.calendar = calendar
    }

    /// The status now, then after every change.
    public func statusUpdates() -> AsyncStream<HolidaySyncStatus> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<HolidaySyncStatus>.makeStream(bufferingPolicy: .bufferingNewest(1))
        subscribers[id] = continuation
        continuation.yield(status)
        continuation.onTermination = { [weak self] _ in
            Task { await self?.unsubscribe(id) }
        }
        return stream
    }

    /// D17 (a): the country list, when the picker opens and nothing is cached.
    public func loadCountriesIfNeeded() async {
        do {
            guard try await stores.holidays.countries().isEmpty else { return }
        } catch {
            logger.error("Reading countries failed: \(String(describing: error), privacy: .private)")
        }
        await run([.countries])
    }

    /// D17 (b) and (c): the current and next year of a newly saved country, or on Refresh. Refresh also retries the
    /// country list while it is missing.
    public func fetch(countryCode: String) async {
        guard HolidayRegion.isCountryCode(countryCode) else { return }
        let year = today.year
        await run([.year(year, countryCode: countryCode), .year(year + 1, countryCode: countryCode)])
    }

    /// D17 (d): at most once a day, only the years the cache lacks, and only with a country saved.
    public func dailyCheck() async {
        let region = await ScheduleRepository.load(from: stores.settings).settings.holidays.region
        guard let region else { return }
        do {
            let years = HolidayRefreshRules.yearsToFetch(
                region: region,
                cachedYears: Set(try await stores.holidays.cachedYears(countryCode: region.countryCode).keys),
                lastAttempt: try await stores.settings.value(DayKey.self, for: .holidayLastAttempt), today: today)
            guard !years.isEmpty else { return }
            try await stores.settings.setValue(today, for: .holidayLastAttempt)
            await run(years.map { .year($0, countryCode: region.countryCode) })
        } catch {
            logger.error("The daily holiday check failed: \(String(describing: error), privacy: .private)")
        }
    }

    private var today: DayKey { DayKey(time.now, calendar: calendar) }

    private func run(_ requests: [Request]) async {
        if runningBatches == 0 { failed = false }
        runningBatches += 1
        publish(.fetching)
        let tasks = requests.map { task(for: $0) }
        for task in tasks where !(await task.value) { failed = true }
        runningBatches -= 1
        if runningBatches == 0 { publish(failed ? .failed : .idle) }
    }

    private func task(for request: Request) -> Task<Bool, Never> {
        if let running = inFlight[request] { return running }
        let task = Task { await perform(request) }
        inFlight[request] = task
        return task
    }

    private func perform(_ request: Request) async -> Bool {
        defer { inFlight[request] = nil }
        let started = ContinuousClock.now
        do {
            let rows: Int
            switch request {
            case .countries:
                let countries = try await source.countries()
                try await stores.holidays.replaceCountries(countries)
                rows = countries.count
            case .year(let year, let countryCode):
                let holidays = try await source.holidays(year: year, countryCode: countryCode)
                try await stores.holidays.replaceHolidays(
                    holidays, countryCode: countryCode, year: year, fetchedAt: time.now)
                rows = holidays.count
            }
            let elapsed = String(describing: ContinuousClock.now - started)
            logger.notice(
                "Fetched \(String(describing: request), privacy: .public): \(rows) rows in \(elapsed, privacy: .public)"
            )
            return true
        } catch {
            logger.error(
                "Fetching \(String(describing: request), privacy: .public) failed: \(String(describing: error), privacy: .private)"
            )
            return false
        }
    }

    private func publish(_ new: HolidaySyncStatus) {
        status = new
        for continuation in subscribers.values { continuation.yield(new) }
    }

    private func unsubscribe(_ id: UUID) {
        subscribers[id] = nil
    }
}

extension SettingKey {
    /// The last day the daily holiday check fetched (D17 d).
    public static let holidayLastAttempt = SettingKey("schedule.holidayLastAttempt")
}
