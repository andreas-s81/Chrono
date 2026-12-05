import ChronoCore
import Foundation
import Synchronization

/// 09:00 on the test day; `at(m)` is `m` minutes later.
let serviceNineAM = Date(timeIntervalSince1970: 1_800_000_000)
func at(_ minutes: Double) -> Date { serviceNineAM.addingTimeInterval(minutes * 60) }

/// A clock the test moves by hand.
final class MovableClock: TimeSource {
    private let current: Mutex<Date>

    init(_ start: Date) {
        current = Mutex(start)
    }

    var now: Date { current.withLock { $0 } }

    func set(_ date: Date) {
        current.withLock { $0 = date }
    }
}

/// An `ActiveSessionStore` that forwards to the fake and counts every write, so a test can prove a command wrote
/// nothing.
final class CountingSessionStore: ActiveSessionStore {
    let inner: any ActiveSessionStore
    private let writes = Mutex(0)

    init(inner: any ActiveSessionStore) {
        self.inner = inner
    }

    var writeCount: Int { writes.withLock { $0 } }

    func load() async throws -> ActiveSession? { try await inner.load() }

    func save(_ session: ActiveSession) async throws {
        writes.withLock { $0 += 1 }
        try await inner.save(session)
    }

    func discard() async throws {
        writes.withLock { $0 += 1 }
        try await inner.discard()
    }

    func commit(_ entry: TimeEntry) async throws {
        writes.withLock { $0 += 1 }
        try await inner.commit(entry)
    }

    func commit(_ entry: TimeEntry, thenStart next: ActiveSession) async throws {
        writes.withLock { $0 += 1 }
        try await inner.commit(entry, thenStart: next)
    }

    func observe() -> AsyncThrowingStream<ActiveSession?, any Error> { inner.observe() }
}

/// A service over fresh in-memory stores with one tag, `deepwork`, and a clock starting at 09:00.
struct ServiceHarness {
    let stores = InMemoryStores()
    let clock = MovableClock(serviceNineAM)
    let sessions: CountingSessionStore
    let service: TimerService
    let tag = ChronoCore.Tag(name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)

    init() async throws {
        sessions = CountingSessionStore(inner: stores.activeSession)
        service = TimerService(activeSession: sessions, time: clock)
        try await stores.tags.insert(tag)
    }

    /// Every entry in the store, oldest first.
    func entries() async throws -> [TimeEntry] {
        try await stores.entries.entries(overlapping: DateInterval(start: at(-24 * 60), end: at(7 * 24 * 60)))
    }
}
