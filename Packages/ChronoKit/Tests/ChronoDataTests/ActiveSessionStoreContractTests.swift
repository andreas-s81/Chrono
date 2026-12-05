import ChronoCore
import Foundation
import Testing

@testable import ChronoData

@Suite("ActiveSessionStore contract", .timeLimit(.minutes(1)))
struct ActiveSessionStoreContractTests {
    @Test("Nothing saved loads as nil", arguments: StoreKind.allCases)
    func nothingSavedIsNil(kind: StoreKind) async throws {
        #expect(try await kind.makeStores().activeSession.load() == nil)
    }

    @Test("A saved session loads back unchanged, tags in order", arguments: StoreKind.allCases)
    func savedSessionLoadsBack(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("a", "b")
        let session = makeSession(tags: [tags[1], tags[0]])

        try await stores.activeSession.save(session)

        #expect(try await stores.activeSession.load() == session)
    }

    @Test("Saving again replaces the single session (pause, rename, retag)", arguments: StoreKind.allCases)
    func savingAgainReplaces(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("a", "b")
        try await stores.activeSession.save(makeSession(tags: tags))
        var paused = makeSession("Renamed", tags: [tags[1]])
        paused.pausedSince = Date.testReference.addingTimeInterval(900)
        paused.pauses.append(Pause(startedAt: .testReference + 300, endedAt: .testReference + 420, kind: .idle))
        paused.notes = nil

        try await stores.activeSession.save(paused)

        #expect(try await stores.activeSession.load() == paused)
    }

    @Test("Discard removes the session; discarding nothing is fine", arguments: StoreKind.allCases)
    func discardRemovesSession(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("a")
        try await stores.activeSession.save(makeSession(tags: tags))

        try await stores.activeSession.discard()
        try await stores.activeSession.discard()

        #expect(try await stores.activeSession.load() == nil)
        let fresh = makeSession()
        try await stores.activeSession.save(fresh)  // no leftover tags or pauses from the discarded one
        #expect(try await stores.activeSession.load()?.tagIDs == [])
        #expect(try await stores.activeSession.load()?.pauses == fresh.pauses)
    }

    @Test("Invalid sessions and unknown tags are rejected", arguments: StoreKind.allCases)
    func invalidSessionsAreRejected(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        var pausedBeforeStart = makeSession()
        pausedBeforeStart.pausedSince = Date.testReference.addingTimeInterval(-5)
        await #expect(throws: PersistenceError.invalidEntry(.endBeforeStart)) {
            try await stores.activeSession.save(pausedBeforeStart)
        }

        let ghost = UUID()
        var unknownTag = makeSession()
        unknownTag.tagIDs = [ghost]
        await #expect(throws: PersistenceError.unknownTag(ghost)) { try await stores.activeSession.save(unknownTag) }

        #expect(try await stores.activeSession.load() == nil)
    }

    @Test("Commit writes the entry and clears the session together", arguments: StoreKind.allCases)
    func commitIsAtomicOnSuccess(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("deepwork")
        try await stores.activeSession.save(makeSession(tags: tags))
        let entry = makeEntry("Refactoring telemetry pipeline", tags: tags)

        try await stores.activeSession.commit(entry)

        #expect(try await stores.entries.entry(id: entry.id) == entry)
        #expect(try await stores.activeSession.load() == nil)
    }

    @Test("A failing commit leaves the session untouched and writes no entry", arguments: StoreKind.allCases)
    func commitIsAtomicOnFailure(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let session = makeSession()
        try await stores.activeSession.save(session)
        var invalid = makeEntry(length: 60)
        invalid.activeDuration = .seconds(61)
        let ghost = UUID()
        var unknownTag = makeEntry()
        unknownTag.tagIDs = [ghost]

        await #expect(throws: PersistenceError.invalidEntry(.activeDurationExceedsSpan)) {
            try await stores.activeSession.commit(invalid)
        }
        await #expect(throws: PersistenceError.unknownTag(ghost)) {
            try await stores.activeSession.commit(unknownTag)
        }

        #expect(try await stores.activeSession.load() == session)
        #expect(try await stores.entries.entries(overlapping: interval(from: -86_400, length: 172_800)).isEmpty)
    }

    @Test("Committing without a session throws notFound and writes nothing", arguments: StoreKind.allCases)
    func commitWithoutSessionThrows(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let entry = makeEntry()

        await #expect(throws: PersistenceError.notFound) { try await stores.activeSession.commit(entry) }
        #expect(try await stores.entries.entry(id: entry.id) == nil)
    }

    @Test("Deleting a tag removes it from the running session", arguments: StoreKind.allCases)
    func deletingTagUpdatesSession(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        let tags = try await stores.makeTags("a", "b")
        try await stores.activeSession.save(makeSession(tags: tags))

        try await stores.tags.delete(id: tags[0].id)

        #expect(try await stores.activeSession.load()?.tagIDs == [tags[1].id])
    }

    @Test("Observation emits on save, commit and discard", arguments: StoreKind.allCases)
    func observationEmits(kind: StoreKind) async throws {
        let stores = try kind.makeStores()
        var iterator = stores.activeSession.observe().makeAsyncIterator()
        #expect(try await nextValue(of: &iterator) == .some(nil))

        let session = makeSession()
        try await stores.activeSession.save(session)
        #expect(try await nextValue(of: &iterator) == .some(session))

        try await stores.activeSession.commit(makeEntry())
        #expect(try await nextValue(of: &iterator) == .some(nil))

        try await stores.activeSession.save(session)
        #expect(try await nextValue(of: &iterator) == .some(session))
        try await stores.activeSession.discard()
        #expect(try await nextValue(of: &iterator) == .some(nil))
    }
}

@Suite("ActiveSession durability")
struct ActiveSessionDurabilityTests {
    @Test("A running session survives closing and reopening the database file")
    func sessionSurvivesReopen() async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }  // best-effort cleanup
        let file = directory.appending(path: "chrono.sqlite")
        let time = FixedTimeSource(.testReference)
        let tag = Tag(name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)
        let session = makeSession(tags: [tag])
        do {
            let database = try AppDatabase.onDisk(at: file)
            try await GRDBTagStore(database: database, time: time).insert(tag)
            try await GRDBActiveSessionStore(database: database, time: time).save(session)
        }

        let reopened = try AppDatabase.onDisk(at: file)

        #expect(try await GRDBActiveSessionStore(database: reopened, time: time).load() == session)
    }
}
