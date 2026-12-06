import ChronoCore
import Foundation
import Testing

private func day(_ month: Int, _ day: Int, year: Int = 2026) -> DayKey { DayKey(year: year, month: month, day: day) }

private let august = day(8, 1)...day(8, 31)

@Suite("DayOffStore contract (spec schedule D29)")
struct DayOffStoreContractTests {
    @Test("Days are marked, re-marked with another kind, removed and read by range", arguments: StoreKind.allCases)
    func crud(kind: StoreKind) async throws {
        let store = try kind.makeStores().daysOff
        try await store.setDaysOff(.vacation, for: [day(8, 3), day(8, 4), day(8, 5)])
        try await store.setDaysOff(.sick, for: [day(8, 4)])
        try await store.setDaysOff(.timeOffInLieu, for: [day(9, 1)])

        #expect(try await store.daysOff(in: august) == [day(8, 3): .vacation, day(8, 4): .sick, day(8, 5): .vacation])
        try await store.setDaysOff(nil, for: [day(8, 3), day(8, 20)])
        #expect(try await store.daysOff(in: august) == [day(8, 4): .sick, day(8, 5): .vacation])
        #expect(try await store.daysOff(in: day(9, 1)...day(9, 30)) == [day(9, 1): .timeOffInLieu])
    }

    @Test("An empty list changes nothing", arguments: StoreKind.allCases)
    func empty(kind: StoreKind) async throws {
        let store = try kind.makeStores().daysOff
        try await store.setDaysOff(.vacation, for: [])
        #expect(try await store.daysOff(in: august).isEmpty)
    }

    @Test("Changes are observed, a removal included", arguments: StoreKind.allCases)
    func observation(kind: StoreKind) async throws {
        let store = try kind.makeStores().daysOff
        var values = store.observeDaysOff(in: august).makeAsyncIterator()
        #expect(try await nextValue(of: &values) == [:])

        try await store.setDaysOff(.vacation, for: [day(8, 3)])
        #expect(try await nextValue(of: &values) == [day(8, 3): .vacation])
        try await store.setDaysOff(nil, for: [day(8, 3)])
        #expect(try await nextValue(of: &values) == [:])
    }
}
