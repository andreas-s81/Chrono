import ChronoCore
import ChronoData
import Testing

@Suite("Stores wiring")
struct StoresWiringTests {
    @Test("AppDatabase hands out working stores that share one database")
    func appDatabaseStoresShareOneDatabase() async throws {
        let stores = try AppDatabase.inMemory().stores(time: FixedTimeSource(.testReference))
        let tag = Tag(name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)
        try await stores.tags.insert(tag)
        try await stores.activeSession.save(makeSession(tags: [tag]))
        try await stores.settings.setValue("obsidian", for: SettingKey("theme"))

        try await stores.activeSession.commit(makeEntry(tags: [tag]))

        #expect(
            try await stores.entries.totals(startingIn: nil).byTag
                == [tag.id: EntryTotals(entryCount: 1, activeDuration: .seconds(3_600))])
        #expect(try await stores.settings.value(String.self, for: SettingKey("theme")) == "obsidian")
    }

    @Test("In-memory fakes come as the same Stores bundle")
    func inMemoryStoresBundle() async throws {
        let stores = InMemoryStores().stores
        try await stores.tags.insert(Tag(name: "x", colorHex: "#ff6b35", sortOrder: 0))
        #expect(try await stores.tags.tags(includeArchived: false).count == 1)
    }
}
