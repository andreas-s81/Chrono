import ChronoCore
import Foundation
import Testing

/// Spec persistence (revision 3): an insert never overwrites. An id that is already stored throws `.duplicateID` and
/// changes nothing, on GRDB and on the in-memory fakes alike.
@Suite("Duplicate id contract", .timeLimit(.minutes(1)))
struct DuplicateIDContractTests {
    private static let everything = DateInterval(start: .distantPast, end: .distantFuture)

    @Test("Inserting an entry whose id exists throws and keeps the stored one", arguments: StoreKind.allCases)
    func entry(_ kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let entry = makeEntry("Original")
        try await stores.entries.insert(entry)
        var copy = makeEntry("Copy", at: 7_200)
        copy.id = entry.id
        await #expect(throws: PersistenceError.duplicateID(entry.id)) { try await stores.entries.insert(copy) }
        #expect(try await stores.entries.entries(overlapping: Self.everything) == [entry])
    }

    @Test("Committing an entry whose id exists throws and keeps the session", arguments: StoreKind.allCases)
    func commit(_ kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let entry = makeEntry("Original")
        try await stores.entries.insert(entry)
        let session = ActiveSession(title: "Running", firstStartedAt: .testReference.addingTimeInterval(7_200))
        try await stores.activeSession.save(session)
        var committed = makeEntry("Committed", at: 7_200)
        committed.id = entry.id
        await #expect(throws: PersistenceError.duplicateID(entry.id)) {
            try await stores.activeSession.commit(committed)
        }
        await #expect(throws: PersistenceError.duplicateID(entry.id)) {
            try await stores.activeSession.commit(
                committed, thenStart: ActiveSession(title: "Next", firstStartedAt: .testReference))
        }
        #expect(try await stores.activeSession.load() == session)
        #expect(try await stores.entries.entries(overlapping: Self.everything) == [entry])
    }

    @Test("Inserting a tag whose id exists throws and keeps the stored one", arguments: StoreKind.allCases)
    func tag(_ kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tag = try #require(try await stores.makeTags("deepwork").first)
        var renamed = Tag(name: "other", colorHex: "#4ea8de", sortOrder: 3)
        renamed.id = tag.id
        await #expect(throws: PersistenceError.duplicateID(tag.id)) { try await stores.tags.insert(renamed) }
        #expect(try await stores.tags.tags(includeArchived: true).map(\.name) == ["deepwork"])
    }
}
