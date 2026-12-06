import ChronoCore
import Foundation
import Testing

private struct Workweek: Codable, Equatable, Sendable {
    var days: [Int]
    var weeklyTargetHours: Double
    var holidaysCalendar: String?
}

extension SettingKey {
    fileprivate static let name = SettingKey("test.name")
    fileprivate static let count = SettingKey("test.count")
    fileprivate static let enabled = SettingKey("test.enabled")
    fileprivate static let workweek = SettingKey("test.workweek")
}

@Suite("SettingsStore contract")
struct SettingsStoreContractTests {
    @Test("Strings, integers, booleans and structs round-trip", arguments: StoreKind.allCases)
    func valuesRoundTrip(kind: StoreKind) async throws {
        let settings = try kind.makeStores().settings
        let workweek = Workweek(days: [1, 2, 3, 4, 5], weeklyTargetHours: 40, holidaysCalendar: nil)

        try await settings.setValue("Obsidian", for: .name)
        try await settings.setValue(42, for: .count)
        try await settings.setValue(true, for: .enabled)
        try await settings.setValue(workweek, for: .workweek)

        #expect(try await settings.value(String.self, for: .name) == "Obsidian")
        #expect(try await settings.value(Int.self, for: .count) == 42)
        #expect(try await settings.value(Bool.self, for: .enabled) == true)
        #expect(try await settings.value(Workweek.self, for: .workweek) == workweek)
    }

    @Test("A missing key reads as nil", arguments: StoreKind.allCases)
    func missingKeyIsNil(kind: StoreKind) async throws {
        #expect(try await kind.makeStores().settings.value(String.self, for: .name) == nil)
    }

    @Test("Setting a value again overwrites it; setting nil deletes it", arguments: StoreKind.allCases)
    func overwriteAndDelete(kind: StoreKind) async throws {
        let settings = try kind.makeStores().settings
        try await settings.setValue(1, for: .count)
        try await settings.setValue(2, for: .count)
        #expect(try await settings.value(Int.self, for: .count) == 2)

        try await settings.setValue(Int?.none, for: .count)
        #expect(try await settings.value(Int.self, for: .count) == nil)
    }

    @Test("Reading a value as the wrong type throws instead of looking unset", arguments: StoreKind.allCases)
    func wrongTypeThrows(kind: StoreKind) async throws {
        let settings = try kind.makeStores().settings
        try await settings.setValue("forty-two", for: .count)

        await #expect(throws: PersistenceError.unreadableSetting(key: "test.count")) {
            try await settings.value(Int.self, for: .count)
        }
    }

    @Test("A value is observed: first as it is, then after every change", arguments: StoreKind.allCases)
    func observation(kind: StoreKind) async throws {
        let settings = try kind.makeStores().settings
        var values = settings.observeValue(Int.self, for: .count).makeAsyncIterator()
        #expect(try await nextValue(of: &values) == .some(nil))

        try await settings.setValue(1, for: .count)
        #expect(try await nextValue(of: &values) == 1)
        try await settings.setValue("elsewhere", for: .name)
        try await settings.setValue(Int?.none, for: .count)
        #expect(try await nextValue(of: &values) == .some(nil))
    }

    @Test("An unreadable value ends the observation with an error", arguments: StoreKind.allCases)
    func unreadableObservation(kind: StoreKind) async throws {
        let settings = try kind.makeStores().settings
        try await settings.setValue("words", for: .count)

        var values = settings.observeValue(Int.self, for: .count).makeAsyncIterator()
        await #expect(throws: PersistenceError.unreadableSetting(key: "test.count")) { _ = try await values.next() }
    }
}
