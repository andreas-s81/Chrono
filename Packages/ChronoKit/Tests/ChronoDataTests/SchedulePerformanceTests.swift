import ChronoCore
import Foundation
import Testing

@testable import ChronoData

/// Spec schedule criterion 12 (Debug build, this Mac): a year of daily targets with 50 overrides and two years of
/// cached holidays.
@Suite("Schedule performance", .serialized)
struct SchedulePerformanceTests {
    private static let overrideCount = 50
    private static let holidaysPerYear = 14

    private func filledStores() async throws -> Stores {
        let database = try AppDatabase.inMemory()
        let stores = database.stores(time: FixedTimeSource(.testReference))
        for year in [2026, 2027] {
            let first = DayKey(year: year, month: 1, day: 1)
            let holidays = try (0..<Self.holidaysPerYear).map { index in
                PublicHoliday(day: try #require(first.adding(days: index * 25)), localName: "Tag", name: "Day \(index)")
            }
            try await stores.holidays.replaceHolidays(
                holidays, countryCode: "DE", year: year, fetchedAt: .testReference)
        }
        let start = DayKey(year: 2026, month: 1, day: 1)
        for index in 0..<Self.overrideCount {
            try await stores.targetOverrides.setOverride(.hours(4), for: try #require(start.adding(days: index * 7)))
        }
        var settings = ScheduleDefaults.settings
        settings.holidays = HolidaySettings(region: HolidayRegion(countryCode: "DE"), adjustsQuota: true)
        try await ScheduleRepository.save(settings, to: stores.settings)
        return stores
    }

    @Test("A year of targets takes under 20 ms")
    func yearOfTargets() async throws {
        let stores = try await filledStores()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        let service = DailyTargetService(stores: stores, calendar: calendar)
        let year = DayKey(year: 2026, month: 1, day: 1)...DayKey(year: 2026, month: 12, day: 31)
        _ = try await service.targets(in: year)  // warm-up: first queries compile statements

        let started = ContinuousClock.now
        let targets = try await service.targets(in: year)
        let elapsed = ContinuousClock.now - started

        print("PERF year of targets: \(elapsed)")
        #expect(targets.count == 365)
        #expect(elapsed < .milliseconds(20))
    }
}
