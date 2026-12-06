import ChronoCore
import Foundation
import Synchronization

/// A `TagStore` whose observations the test ends: each delivers no tags at once, then fails when told to. For
/// the paths where a source breaks after the screen has loaded.
final class ScriptedTagStore: TagStore {
    struct Failure: Error, Equatable {}

    private let observers = Mutex<[AsyncThrowingStream<[ChronoCore.Tag], any Error>.Continuation]>([])

    /// How many observations have been started.
    var observerCount: Int { observers.withLock(\.count) }

    /// Ends the observation started `index`th (from 0) with a failure.
    func fail(observer index: Int) {
        observers.withLock { $0[index] }.finish(throwing: Failure())
    }

    func tags(includeArchived: Bool) async throws -> [ChronoCore.Tag] { [] }
    func insert(_ tag: ChronoCore.Tag) async throws {}
    func update(_ tag: ChronoCore.Tag) async throws {}
    func delete(id: ChronoCore.Tag.ID) async throws {}
    func reorder(_ ids: [ChronoCore.Tag.ID]) async throws {}
    func observeTags(includeArchived: Bool) -> AsyncThrowingStream<[ChronoCore.Tag], any Error> {
        let (stream, continuation) = AsyncThrowingStream<[ChronoCore.Tag], any Error>.makeStream()
        continuation.yield([])
        observers.withLock { $0.append(continuation) }
        return stream
    }
}

extension InMemoryStores {
    /// These fakes, with `tags` in place of the tag store.
    func with(tags: ScriptedTagStore) -> Stores {
        Stores(
            tags: tags, entries: entries, activeSession: activeSession, settings: settings,
            targetOverrides: targetOverrides, holidays: holidays,
            daysOff: daysOff)
    }
}
