import ChronoCore
import Foundation

/// A `TagStore` whose every call fails, for the error paths of the tags view models.
struct FailingTagStore: TagStore {
    struct Failure: Error, Equatable {}

    func tags(includeArchived: Bool) async throws -> [ChronoCore.Tag] { throw Failure() }
    func insert(_ tag: ChronoCore.Tag) async throws { throw Failure() }
    func update(_ tag: ChronoCore.Tag) async throws { throw Failure() }
    func delete(id: ChronoCore.Tag.ID) async throws { throw Failure() }
    func reorder(_ ids: [ChronoCore.Tag.ID]) async throws { throw Failure() }
    func observeTags(includeArchived: Bool) -> AsyncThrowingStream<[ChronoCore.Tag], any Error> {
        AsyncThrowingStream { $0.finish(throwing: Failure()) }
    }
}

extension InMemoryStores {
    /// These fakes, except that every tag operation fails.
    var withFailingTags: Stores {
        Stores(
            tags: FailingTagStore(), entries: entries, activeSession: activeSession, settings: settings,
            targetOverrides: targetOverrides, holidays: holidays,
            daysOff: daysOff)
    }
}
