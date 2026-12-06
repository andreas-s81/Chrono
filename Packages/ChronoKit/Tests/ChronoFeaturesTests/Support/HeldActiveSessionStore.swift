import ChronoCore
import Foundation
import Synchronization

/// An `ActiveSessionStore` whose `load()` waits while the test holds it; everything else goes to the wrapped fake.
/// It stops an operation at its first read, so a test can act while that operation is certainly under way instead of
/// hoping two tasks interleave.
final class HeldActiveSessionStore: ActiveSessionStore {
    private struct State {
        var isHeld = false
        var waiting: [CheckedContinuation<Void, Never>] = []
    }

    private let base: any ActiveSessionStore
    private let state = Mutex(State())

    init(base: any ActiveSessionStore) {
        self.base = base
    }

    /// How many loads are waiting for `release()`.
    var waitingCount: Int { state.withLock(\.waiting.count) }

    /// Loads from now on wait until `release()`.
    func hold() {
        state.withLock { $0.isHeld = true }
    }

    /// Lets the waiting loads, and any later one, through.
    func release() {
        let waiting = state.withLock { state in
            state.isHeld = false
            defer { state.waiting = [] }
            return state.waiting
        }
        for load in waiting { load.resume() }
    }

    func load() async throws -> ActiveSession? {
        await withCheckedContinuation { (load: CheckedContinuation<Void, Never>) in
            let passes = state.withLock { state in
                if state.isHeld { state.waiting.append(load) }
                return !state.isHeld
            }
            if passes { load.resume() }
        }
        return try await base.load()
    }

    func save(_ session: ActiveSession) async throws { try await base.save(session) }
    func discard() async throws { try await base.discard() }
    func commit(_ entry: TimeEntry) async throws { try await base.commit(entry) }
    func commit(_ entry: TimeEntry, thenStart next: ActiveSession) async throws {
        try await base.commit(entry, thenStart: next)
    }
    func observe() -> AsyncThrowingStream<ActiveSession?, any Error> { base.observe() }
}

extension InMemoryStores {
    /// These fakes, with a session store the test can hold.
    func withHeldSession() -> (Stores, HeldActiveSessionStore) {
        let held = HeldActiveSessionStore(base: activeSession)
        let stores = Stores(
            tags: tags, entries: entries, activeSession: held, settings: settings,
            targetOverrides: targetOverrides, holidays: holidays, daysOff: daysOff)
        return (stores, held)
    }
}
