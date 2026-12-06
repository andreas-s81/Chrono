import ChronoCore
import Foundation
import Synchronization

/// An `ActiveSessionStore` whose first observation fails; everything else goes to the wrapped fake. For the
/// models that follow the session for the app's lifetime and must start following again.
final class FlakyActiveSessionStore: ActiveSessionStore {
    struct Failure: Error, Equatable {}

    private let base: any ActiveSessionStore
    private let observations = Mutex(0)

    init(base: any ActiveSessionStore) {
        self.base = base
    }

    /// How many observations have been started.
    var observationCount: Int { observations.withLock { $0 } }

    func load() async throws -> ActiveSession? { try await base.load() }
    func save(_ session: ActiveSession) async throws { try await base.save(session) }
    func discard() async throws { try await base.discard() }
    func commit(_ entry: TimeEntry) async throws { try await base.commit(entry) }
    func commit(_ entry: TimeEntry, thenStart next: ActiveSession) async throws {
        try await base.commit(entry, thenStart: next)
    }

    func observe() -> AsyncThrowingStream<ActiveSession?, any Error> {
        let isFirst = observations.withLock { count in
            count += 1
            return count == 1
        }
        guard !isFirst else { return AsyncThrowingStream { $0.finish(throwing: Failure()) } }
        return base.observe()
    }
}

extension InMemoryStores {
    /// These fakes, with a session store whose first observation fails.
    func withFlakySession() -> (Stores, FlakyActiveSessionStore) {
        let flaky = FlakyActiveSessionStore(base: activeSession)
        let stores = Stores(
            tags: tags, entries: entries, activeSession: flaky, settings: settings,
            targetOverrides: targetOverrides, holidays: holidays,
            daysOff: daysOff)
        return (stores, flaky)
    }
}
