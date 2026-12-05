import ChronoCore
import Foundation
import Testing

private func tag(_ name: String, sortOrder: Int = 0, archived: Bool = false, color: String = "#ff6b35") -> Tag {
    Tag(name: name, colorHex: color, sortOrder: sortOrder, isArchived: archived)
}

@Suite("TagStore contract", .timeLimit(.minutes(1)))
struct TagStoreContractTests {
    @Test("Inserted tags come back sorted by sortOrder", arguments: StoreKind.allCases)
    func insertedTagsComeBackSorted(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        let (a, b, c) = (tag("a", sortOrder: 2), tag("b", sortOrder: 0), tag("c", sortOrder: 1))
        for item in [a, b, c] { try await store.insert(item) }

        #expect(try await store.tags(includeArchived: false) == [b, c, a])
    }

    @Test("Archived tags are only returned when asked for", arguments: StoreKind.allCases)
    func archivedTagsAreFiltered(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        let (active, archived) = (tag("active", sortOrder: 0), tag("old", sortOrder: 1, archived: true))
        try await store.insert(active)
        try await store.insert(archived)

        #expect(try await store.tags(includeArchived: false) == [active])
        #expect(try await store.tags(includeArchived: true) == [active, archived])
    }

    @Test("Names are stored normalized (trimmed)", arguments: StoreKind.allCases)
    func namesAreStoredNormalized(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        try await store.insert(tag("  deepwork "))

        #expect(try await store.tags(includeArchived: false).map(\.name) == ["deepwork"])
    }

    @Test("Update changes every editable field", arguments: StoreKind.allCases)
    func updateChangesFields(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        var original = tag("deepwork")
        try await store.insert(original)
        original.name = "focus"
        original.colorHex = "#4ea8de"
        original.isArchived = true
        original.sortOrder = 7

        try await store.update(original)

        #expect(try await store.tags(includeArchived: true) == [original])
    }

    @Test("Updating or deleting a missing tag throws notFound", arguments: StoreKind.allCases)
    func missingTagThrowsNotFound(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        await #expect(throws: PersistenceError.notFound) { try await store.update(tag("ghost")) }
        await #expect(throws: PersistenceError.notFound) { try await store.delete(id: UUID()) }
    }

    @Test("Delete removes the tag", arguments: StoreKind.allCases)
    func deleteRemovesTag(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        let (keep, remove) = (tag("keep", sortOrder: 0), tag("remove", sortOrder: 1))
        try await store.insert(keep)
        try await store.insert(remove)

        try await store.delete(id: remove.id)

        #expect(try await store.tags(includeArchived: true) == [keep])
    }

    @Test(
        "Names are unique ignoring case, including non-ASCII letters",
        arguments: StoreKind.allCases, [("engineering", "Engineering"), ("büro", "BÜRO"), ("Ärger", "ärger")])
    func namesAreUniqueIgnoringCase(kind: StoreKind, names: (String, String)) async throws {
        let store = try kind.makeStores().tags
        try await store.insert(tag(names.0))

        await #expect(throws: PersistenceError.duplicateTagName(names.1)) {
            try await store.insert(tag(names.1, sortOrder: 1))
        }
    }

    @Test(
        "Renaming onto another tag's name is a duplicate; changing your own case is not", arguments: StoreKind.allCases)
    func renameUniqueness(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        var deepwork = tag("deepwork", sortOrder: 0)
        try await store.insert(deepwork)
        try await store.insert(tag("büro", sortOrder: 1))

        deepwork.name = "Büro"
        await #expect(throws: PersistenceError.duplicateTagName("Büro")) { try await store.update(deepwork) }

        deepwork.name = "DeepWork"
        try await store.update(deepwork)
        #expect(try await store.tags(includeArchived: false).first?.name == "DeepWork")
    }

    @Test("Invalid tags are rejected with the validation reason", arguments: StoreKind.allCases)
    func invalidTagsAreRejected(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        await #expect(throws: PersistenceError.invalidTag(.invalidNameCharacters)) {
            try await store.insert(tag("deep work"))
        }
        await #expect(throws: PersistenceError.invalidTag(.invalidColor)) {
            try await store.insert(tag("deepwork", color: "orange"))
        }
        #expect(try await store.tags(includeArchived: true).isEmpty)
    }

    @Test(
        "Reorder rewrites sortOrder; unlisted tags keep their order after the listed ones",
        arguments: StoreKind.allCases)
    func reorderRewritesSortOrder(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        let tags = (0..<4).map { tag("t\($0)", sortOrder: $0) }
        for item in tags { try await store.insert(item) }

        try await store.reorder([tags[2].id, tags[0].id])

        let reordered = try await store.tags(includeArchived: true)
        #expect(reordered.map(\.name) == ["t2", "t0", "t1", "t3"])
        #expect(reordered.map(\.sortOrder) == [0, 1, 2, 3])
    }

    @Test("Reordering with an unknown id throws notFound and changes nothing", arguments: StoreKind.allCases)
    func reorderWithUnknownIdThrows(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        let (a, b) = (tag("a", sortOrder: 0), tag("b", sortOrder: 1))
        try await store.insert(a)
        try await store.insert(b)

        await #expect(throws: PersistenceError.notFound) { try await store.reorder([b.id, UUID()]) }
        #expect(try await store.tags(includeArchived: true) == [a, b])
    }

    @Test("Observation emits the current tags, then again after a change", arguments: StoreKind.allCases)
    func observationEmitsChanges(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        let existing = tag("existing", sortOrder: 0)
        try await store.insert(existing)
        var iterator = store.observeTags(includeArchived: false).makeAsyncIterator()

        #expect(try await nextValue(of: &iterator) == [existing])

        let added = tag("added", sortOrder: 1)
        try await store.insert(added)
        #expect(try await nextValue(of: &iterator) == [existing, added])
    }

    @Test("Short code, description, type and weekly target round-trip, normalized", arguments: StoreKind.allCases)
    func newFieldsRoundTrip(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        var writing = tag("writing")
        writing.shortCode = "wrt"
        writing.summary = " Essays "
        writing.kind = "Ops"
        writing.weeklyTarget = .hours(4)
        try await store.insert(writing)

        let stored = try #require(try await store.tags(includeArchived: false).first)
        #expect(stored.shortCode == "WRT")
        #expect(stored.summary == "Essays")
        #expect(stored.kind == "Ops")
        #expect(stored.weeklyTarget == .hours(4))

        var cleared = stored
        cleared.shortCode = nil
        cleared.summary = nil
        cleared.kind = nil
        cleared.weeklyTarget = nil
        try await store.update(cleared)
        #expect(try await store.tags(includeArchived: false) == [cleared])
    }

    @Test("Short codes are unique ignoring case, archived tags included", arguments: StoreKind.allCases)
    func shortCodesAreUnique(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        var writing = tag("writing", archived: true)
        writing.shortCode = "WRT"
        try await store.insert(writing)

        var other = tag("wrestling", sortOrder: 1)
        other.shortCode = "Wrt"
        await #expect(throws: PersistenceError.duplicateShortCode("WRT")) { try await store.insert(other) }

        other.shortCode = nil
        try await store.insert(other)
        other.shortCode = "wrt"
        await #expect(throws: PersistenceError.duplicateShortCode("WRT")) { try await store.update(other) }

        writing.colorHex = "#4ea8de"
        try await store.update(writing)  // a tag never collides with itself
    }

    @Test("Tags without a short code never collide", arguments: StoreKind.allCases)
    func missingCodesNeverCollide(kind: StoreKind) async throws {
        let store = try kind.makeStores().tags
        try await store.insert(tag("one"))
        try await store.insert(tag("two", sortOrder: 1))
        #expect(try await store.tags(includeArchived: false).count == 2)
    }
}
