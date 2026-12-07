import ChronoCore
import Foundation
import Testing

/// Spec schedule D26–D31: the service turns markers into targets and statuses and follows them.
@Suite("DailyTargetService: days off", .timeLimit(.minutes(1)))
struct DayOffServiceTests {
    private let stores = InMemoryStores().stores
    private var service: DailyTargetService { DailyTargetService(stores: stores, calendar: berlin) }
    private let wednesday = day(8, 5)
    private let week = day(8, 3)...day(8, 9)

    @Test("A vacation day expects nothing, a time off in lieu day keeps its target, removing restores it")
    func targets() async throws {
        #expect(try await service.target(on: wednesday) == .hours(8))
        try await stores.daysOff.setDaysOff(.vacation, for: [wednesday])
        #expect(try await service.target(on: wednesday) == .zero)
        try await stores.daysOff.setDaysOff(.timeOffInLieu, for: [wednesday])
        #expect(try await service.target(on: wednesday) == .hours(8))
        try await stores.daysOff.setDaysOff(nil, for: [wednesday])
        #expect(try await service.status(on: wednesday) == DayStatus(target: .hours(8)))
    }

    @Test("One call gives the whole week's statuses; the week's target follows the markers")
    func statuses() async throws {
        try await stores.daysOff.setDaysOff(.sick, for: [day(8, 3), day(8, 4)])
        try await stores.daysOff.setDaysOff(.timeOffInLieu, for: [wednesday])

        let statuses = try await service.statuses(in: week)

        #expect(statuses.count == 7)
        #expect(statuses[day(8, 3)] == DayStatus(target: .zero, kind: .sick))
        #expect(statuses[wednesday] == DayStatus(target: .hours(8), kind: .timeOffInLieu))
        #expect(statuses[day(8, 8)] == DayStatus(target: .zero))
        let weekStart = try #require(berlin.date(from: DateComponents(year: 2026, month: 8, day: 5, hour: 12)))
        #expect(try await service.weeklyTarget(containing: weekStart) == .hours(24))
    }

    @Test("A status names the region's holidays, joining two on one day, and only the region's")
    func holidayNames() async throws {
        let value = settings {
            $0.holidays = HolidaySettings(region: HolidayRegion(countryCode: "DE"), adjustsQuota: true)
        }
        try await ScheduleRepository.save(value, to: stores.settings)
        try await stores.holidays.replaceHolidays(
            [
                holiday(wednesday, "Founders' Day"), holiday(wednesday, "Harvest Day"),
                holiday(day(8, 6), "Elsewhere", regions: ["DE-BY"]),
            ],
            countryCode: "DE", year: 2026, fetchedAt: day(8, 3).noon(in: berlin) ?? .distantPast)

        let statuses = try await service.statuses(in: week)

        #expect(statuses[wednesday]?.holidayName == "Founders' Day · Harvest Day")
        #expect(statuses[wednesday]?.isPublicHoliday == true)
        #expect(statuses[day(8, 6)]?.holidayName == nil)
    }

    @Test("Observing targets and statuses reports a marker change")
    func observation() async throws {
        var targets = service.observeTargets(in: week).makeAsyncIterator()
        var statuses = service.observeStatuses(in: week).makeAsyncIterator()
        #expect(try await targets.next()?[wednesday] == .hours(8))
        #expect(try await statuses.next()?[wednesday]?.kind == nil)

        try await stores.daysOff.setDaysOff(.vacation, for: [wednesday])

        #expect(try await targets.next()?[wednesday] == .zero)
        #expect(try await statuses.next()?[wednesday]?.kind == .vacation)
    }
}
