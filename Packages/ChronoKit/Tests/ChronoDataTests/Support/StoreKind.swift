import ChronoCore
import ChronoData
import Foundation
import Testing

/// Swift Testing also declares `Tag`; this module means Chrono's.
typealias Tag = ChronoCore.Tag

/// The two implementations every contract test runs against.
enum StoreKind: String, CaseIterable, Sendable, CustomTestStringConvertible {
    case grdb
    case inMemory

    var testDescription: String { rawValue }

    /// A fresh, empty set of stores sharing one backing database.
    func makeStores(time: any TimeSource = FixedTimeSource(.testReference)) throws -> TestStores {
        switch self {
        case .grdb:
            let database = try AppDatabase.inMemory()
            return TestStores(
                tags: GRDBTagStore(database: database, time: time),
                entries: GRDBEntryStore(database: database, time: time),
                activeSession: GRDBActiveSessionStore(database: database, time: time),
                settings: GRDBSettingsStore(database: database),
                targetOverrides: GRDBTargetOverrideStore(database: database),
                holidays: GRDBHolidayStore(database: database), daysOff: GRDBDayOffStore(database: database))
        case .inMemory:
            let stores = InMemoryStores()
            return TestStores(
                tags: stores.tags, entries: stores.entries, activeSession: stores.activeSession,
                settings: stores.settings, targetOverrides: stores.targetOverrides, holidays: stores.holidays,
                daysOff: stores.daysOff)
        }
    }
}

struct TestStores {
    let tags: any TagStore
    let entries: any EntryStore
    let activeSession: any ActiveSessionStore
    let settings: any SettingsStore
    let targetOverrides: any TargetOverrideStore
    let holidays: any HolidayStore
    let daysOff: any DayOffStore

    /// Inserts tags named `names` (sortOrder in list order) and returns them.
    @discardableResult
    func makeTags(_ names: String...) async throws -> [Tag] {
        var created: [Tag] = []
        for (index, name) in names.enumerated() {
            let tag = Tag(name: name, colorHex: "#ff6b35", sortOrder: index)
            try await tags.insert(tag)
            created.append(tag)
        }
        return created
    }
}

/// A finished entry `offset` seconds after `.testReference`, lasting `length` seconds, fully active.
func makeEntry(
    _ title: String = "Work", at offset: TimeInterval = 0, length: TimeInterval = 3_600, tags: [Tag] = []
) -> TimeEntry {
    let start = Date.testReference.addingTimeInterval(offset)
    return TimeEntry(
        title: title, startedAt: start, endedAt: start.addingTimeInterval(length),
        activeDuration: .seconds(length), tagIDs: tags.map(\.id))
}

/// A running session that started at `.testReference` and was paused once, from 1 to 3 minutes in.
func makeSession(_ title: String = "Refactoring telemetry pipeline", tags: [Tag] = []) -> ActiveSession {
    let pause = Pause(
        startedAt: Date.testReference.addingTimeInterval(60), endedAt: Date.testReference.addingTimeInterval(180))
    return ActiveSession(
        title: title, firstStartedAt: .testReference, pauses: [pause], notes: "batch emitter",
        tagIDs: tags.map(\.id))
}

/// The interval from `offset` to `offset + length` seconds after `.testReference`.
func interval(from offset: TimeInterval, length: TimeInterval) -> DateInterval {
    DateInterval(start: Date.testReference.addingTimeInterval(offset), duration: length)
}

extension Date {
    /// 2026-12-05 09:00:00 UTC. Whole seconds, so it round-trips through SQLite unchanged.
    static let testReference = Date(timeIntervalSince1970: 1_796_461_200)
}

/// Waits for the next value of an observation and fails if it takes longer than `limit` (scaled on CI).
func nextValue<Value>(
    of iterator: inout AsyncThrowingStream<Value, any Error>.Iterator,
    within limit: Duration = .seconds(1) * budgetScale,
    sourceLocation: SourceLocation = #_sourceLocation
) async throws -> Value? {
    let started = ContinuousClock.now
    let value = try await iterator.next()
    let elapsed = ContinuousClock.now - started
    #expect(elapsed < limit, "observation took \(elapsed)", sourceLocation: sourceLocation)
    return value
}
