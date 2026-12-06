import Foundation
import Testing

@testable import ChronoCore

@Suite("InMemoryBackend")
struct InMemoryBackendTests {
    @Test("A cancelled observation unregisters itself")
    func cancelledObservationUnregisters() async throws {
        let stores = InMemoryStores()
        let stream = stores.tags.observeTags(includeArchived: false)
        let consumer = Task { for try await _ in stream {} }
        await eventually { await stores.tags.backend.observerCount == 1 }

        consumer.cancel()
        _ = await consumer.result

        await eventually { await stores.tags.backend.observerCount == 0 }
    }

    @Test("A failed mutation changes nothing")
    func failedMutationChangesNothing() async throws {
        let stores = InMemoryStores()
        let tag = ChronoCore.Tag(name: "a", colorHex: "#ff6b35", sortOrder: 0)
        try await stores.tags.insert(tag)

        await #expect(throws: PersistenceError.notFound) {
            try await stores.tags.reorder([tag.id, UUID()])
        }
        #expect(try await stores.tags.tags(includeArchived: true) == [tag])
    }
}
