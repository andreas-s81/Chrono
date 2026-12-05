import ChronoCore
import Foundation
import Testing

@testable import ChronoData

/// `ActiveSessionStore.commit(_:thenStart:)`: the atomic switch behind starting a timer while one is active
/// (spec timer-core, D2) and `splitAtIdle`.
@Suite("ActiveSessionStore contract: commit then start", .timeLimit(.minutes(1)))
struct CommitThenStartContractTests {
    /// The next session: started an hour after the reference, with one tag and no pauses.
    private func nextSession(tags: [Tag] = []) -> ActiveSession {
        ActiveSession(
            title: "Next", firstStartedAt: Date.testReference.addingTimeInterval(3_600), tagIDs: tags.map(\.id))
    }

    /// The committed entry, carrying the current session's pause.
    private func committedEntry(tags: [Tag]) -> TimeEntry {
        var entry = makeEntry("Refactoring telemetry pipeline", length: 3_600, tags: tags)
        entry.pauses = makeSession().pauses
        entry.activeDuration = .seconds(3_480)
        return entry
    }

    @Test("On success the entry exists with its pauses and the session is the next one", arguments: StoreKind.allCases)
    func switchesAtomically(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("deepwork", "interface")
        try await stores.activeSession.save(makeSession(tags: [tags[0]]))
        let entry = committedEntry(tags: [tags[0]])
        let next = nextSession(tags: [tags[1]])

        try await stores.activeSession.commit(entry, thenStart: next)

        #expect(try await stores.entries.entry(id: entry.id) == entry)
        #expect(try await stores.activeSession.load() == next)
    }

    @Test("Without a session it throws notFound and writes nothing", arguments: StoreKind.allCases)
    func withoutSession(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let entry = committedEntry(tags: [])

        await #expect(throws: PersistenceError.notFound) {
            try await stores.activeSession.commit(entry, thenStart: nextSession())
        }
        #expect(try await stores.entries.entry(id: entry.id) == nil)
        #expect(try await stores.activeSession.load() == nil)
    }

    @Test("An unknown tag in the entry or the next session changes nothing", arguments: StoreKind.allCases)
    func unknownTagChangesNothing(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("deepwork")
        let current = makeSession(tags: tags)
        try await stores.activeSession.save(current)
        let ghost = Tag(name: "ghost", colorHex: "#ff6b35", sortOrder: 9)

        await #expect(throws: PersistenceError.unknownTag(ghost.id)) {
            try await stores.activeSession.commit(committedEntry(tags: [ghost]), thenStart: nextSession())
        }
        await #expect(throws: PersistenceError.unknownTag(ghost.id)) {
            try await stores.activeSession.commit(committedEntry(tags: tags), thenStart: nextSession(tags: [ghost]))
        }

        #expect(try await stores.activeSession.load() == current)
        #expect(try await stores.entries.entries(overlapping: interval(from: -86_400, length: 172_800)).isEmpty)
    }

    @Test("Observers see the old session, then the next one, never nil in between", arguments: StoreKind.allCases)
    func observersNeverSeeNil(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let current = makeSession()
        try await stores.activeSession.save(current)
        var iterator = stores.activeSession.observe().makeAsyncIterator()
        #expect(try await nextValue(of: &iterator) == .some(current))

        let next = nextSession()
        try await stores.activeSession.commit(committedEntry(tags: []), thenStart: next)

        #expect(try await nextValue(of: &iterator) == .some(next))
    }
}
