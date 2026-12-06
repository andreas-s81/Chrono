import Foundation

/// One fetched country-year in the fake.
struct CachedHolidayYear: Sendable, Equatable {
    var fetchedAt: Date
    var holidays: [PublicHoliday]
}

/// In-memory `TargetOverrideStore`.
public struct InMemoryTargetOverrideStore: TargetOverrideStore {
    let backend: InMemoryBackend

    public func overrides(in range: ClosedRange<DayKey>) async throws -> [DayKey: Duration] {
        await backend.snapshot.targetOverrides.filter { range.contains($0.key) }
    }

    public func setOverride(_ target: Duration?, for day: DayKey) async throws {
        if let target { try TargetOverrideRules.validate(target) }
        try await backend.mutate { (state) throws(PersistenceError) in state.targetOverrides[day] = target }
    }

    public func observeOverrides(in range: ClosedRange<DayKey>)
        -> AsyncThrowingStream<[DayKey: Duration], any Error>
    {
        backend.observe { $0.targetOverrides.filter { range.contains($0.key) } }
    }
}

/// In-memory `DayOffStore`.
public struct InMemoryDayOffStore: DayOffStore {
    let backend: InMemoryBackend

    public func daysOff(in range: ClosedRange<DayKey>) async throws -> [DayKey: DayOffKind] {
        await backend.snapshot.daysOff.filter { range.contains($0.key) }
    }

    public func setDaysOff(_ kind: DayOffKind?, for days: [DayKey]) async throws {
        try await backend.mutate { (state) throws(PersistenceError) in
            for day in days { state.daysOff[day] = kind }
        }
    }

    public func observeDaysOff(in range: ClosedRange<DayKey>) -> AsyncThrowingStream<[DayKey: DayOffKind], any Error> {
        backend.observe { $0.daysOff.filter { range.contains($0.key) } }
    }
}

/// In-memory `HolidayStore`.
public struct InMemoryHolidayStore: HolidayStore {
    let backend: InMemoryBackend

    public func countries() async throws -> [HolidayCountry] {
        await backend.snapshot.holidayCountries
    }

    public func replaceCountries(_ countries: [HolidayCountry]) async throws {
        try HolidayStoreRules.validate(countries)
        try await backend.mutate { (state) throws(PersistenceError) in
            state.holidayCountries = HolidayStoreRules.sorted(countries)
        }
    }

    public func holidays(countryCode: String, years: ClosedRange<Int>) async throws -> [PublicHoliday] {
        let cached = await backend.snapshot.holidayYears[countryCode] ?? [:]
        return HolidayStoreRules.sorted(cached.filter { years.contains($0.key) }.flatMap(\.value.holidays))
    }

    public func replaceHolidays(_ holidays: [PublicHoliday], countryCode: String, year: Int, fetchedAt: Date)
        async throws
    {
        try HolidayStoreRules.validate(holidays, countryCode: countryCode)
        let cached = CachedHolidayYear(fetchedAt: fetchedAt, holidays: holidays)
        try await backend.mutate { (state) throws(PersistenceError) in
            state.holidayYears[countryCode, default: [:]][year] = cached
        }
    }

    public func cachedYears(countryCode: String) async throws -> [Int: Date] {
        (await backend.snapshot.holidayYears[countryCode] ?? [:]).mapValues(\.fetchedAt)
    }

    public func observeHolidays(countryCode: String) -> AsyncThrowingStream<[PublicHoliday], any Error> {
        backend.observe { state in
            HolidayStoreRules.sorted((state.holidayYears[countryCode] ?? [:]).values.flatMap(\.holidays))
        }
    }
}
