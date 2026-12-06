import Foundation

/// In-memory implementations of the store protocols, sharing one backend like the real stores share one
/// database. Used by previews and view-model tests. A contract suite keeps them in step with the GRDB stores.
public struct InMemoryStores: Sendable {
    public let tags: InMemoryTagStore
    public let entries: InMemoryEntryStore
    public let activeSession: InMemoryActiveSessionStore
    public let settings: InMemorySettingsStore
    public let targetOverrides: InMemoryTargetOverrideStore
    public let holidays: InMemoryHolidayStore
    public let daysOff: InMemoryDayOffStore

    public init() {
        let backend = InMemoryBackend()
        tags = InMemoryTagStore(backend: backend)
        entries = InMemoryEntryStore(backend: backend)
        activeSession = InMemoryActiveSessionStore(backend: backend)
        settings = InMemorySettingsStore(backend: backend)
        targetOverrides = InMemoryTargetOverrideStore(backend: backend)
        holidays = InMemoryHolidayStore(backend: backend)
        daysOff = InMemoryDayOffStore(backend: backend)
    }

    /// The same fakes as the `Stores` bundle features receive.
    public var stores: Stores {
        Stores(
            tags: tags, entries: entries, activeSession: activeSession, settings: settings,
            targetOverrides: targetOverrides, holidays: holidays, daysOff: daysOff)
    }
}

/// Everything the fakes store, as one value.
struct InMemorySnapshot: Sendable {
    var tags: [Tag.ID: Tag] = [:]
    var entries: [TimeEntry.ID: TimeEntry] = [:]
    var session: ActiveSession?
    var settings: [SettingKey: String] = [:]
    var targetOverrides: [DayKey: Duration] = [:]
    var daysOff: [DayKey: DayOffKind] = [:]
    var holidayCountries: [HolidayCountry] = []
    /// Per country code, per year.
    var holidayYears: [String: [Int: CachedHolidayYear]] = [:]
}

/// The fakes' shared state. Every mutation notifies observers with the new snapshot.
actor InMemoryBackend {
    private(set) var snapshot = InMemorySnapshot()
    private var observers: [UUID: @Sendable (InMemorySnapshot) -> Void] = [:]

    /// Number of live observations. Lets tests check that cancelled streams clean up.
    var observerCount: Int { observers.count }

    /// Applies `change` atomically: if it throws, nothing is changed.
    func mutate<T: Sendable>(
        _ change: (inout InMemorySnapshot) throws(PersistenceError) -> T
    ) throws(PersistenceError) -> T {
        var copy = snapshot
        let result = try change(&copy)
        snapshot = copy
        for observer in observers.values { observer(copy) }
        return result
    }

    /// A stream of `select(snapshot)`: the current value first, then each distinct change.
    nonisolated func observe<Value: Equatable & Sendable>(
        _ select: @escaping @Sendable (InMemorySnapshot) -> Value
    ) -> AsyncThrowingStream<Value, any Error> {
        AsyncThrowingStream { continuation in
            let id = UUID()
            let task = Task {
                await self.addObserver(id: id, select: select, continuation: continuation)
            }
            continuation.onTermination = { _ in
                task.cancel()
                Task { await self.removeObserver(id: id) }
            }
        }
    }

    private func addObserver<Value: Equatable & Sendable>(
        id: UUID,
        select: @escaping @Sendable (InMemorySnapshot) -> Value,
        continuation: AsyncThrowingStream<Value, any Error>.Continuation
    ) {
        let last = LastValue(select(snapshot))
        continuation.yield(last.value)
        observers[id] = { snapshot in
            let value = select(snapshot)
            if last.replace(with: value) { continuation.yield(value) }
        }
    }

    private func removeObserver(id: UUID) {
        observers[id] = nil
    }
}

/// Remembers the last emitted value so observers skip changes that don't affect them.
/// Only touched from `InMemoryBackend`'s executor, which serializes every access.
private final class LastValue<Value: Equatable>: @unchecked Sendable {
    private(set) var value: Value

    init(_ value: Value) {
        self.value = value
    }

    /// Stores `newValue` and returns true if it differs from the previous value.
    func replace(with newValue: Value) -> Bool {
        guard newValue != value else { return false }
        value = newValue
        return true
    }
}
