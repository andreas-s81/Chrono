import ChronoCore
import Testing

@Suite("AppConfiguration")
struct AppConfigurationTests {
    @Test("Defaults to the on-disk store")
    func defaultsToOnDiskStore() {
        #expect(AppConfiguration(arguments: ["/path/Chrono"]).usesInMemoryStore == false)
    }

    @Test(
        "-ChronoInMemoryStore with a truthy value selects the in-memory store", arguments: ["YES", "yes", "true", "1"])
    func truthyValueSelectsInMemoryStore(value: String) {
        let configuration = AppConfiguration(arguments: ["/path/Chrono", "-ChronoInMemoryStore", value])
        #expect(configuration.usesInMemoryStore)
    }

    @Test("-ChronoInMemoryStore with a falsy or missing value keeps the on-disk store", arguments: [["NO"], ["0"], []])
    func falsyOrMissingValueKeepsOnDiskStore(trailing: [String]) {
        let configuration = AppConfiguration(arguments: ["/path/Chrono", "-ChronoInMemoryStore"] + trailing)
        #expect(configuration.usesInMemoryStore == false)
    }

    @Test("A session is seeded only into the in-memory store (spec tracker)")
    func seed() {
        let seed = ["-ChronoSeedSessionMinutes", "5"]
        let memory = ["-ChronoInMemoryStore", "YES"]
        #expect(AppConfiguration(arguments: memory + seed).seedSessionMinutes == 5)
        #expect(AppConfiguration(arguments: seed).seedSessionMinutes == nil)
        #expect(AppConfiguration(arguments: memory).seedSessionMinutes == nil)
        #expect(AppConfiguration(arguments: memory + ["-ChronoSeedSessionMinutes", "0"]).seedSessionMinutes == nil)
        #expect(AppConfiguration(arguments: memory + ["-ChronoSeedSessionMinutes"]).seedSessionMinutes == nil)
    }

    @Test("The menu-bar panel opens at launch only for the in-memory store (spec menu-bar)")
    func opensMenuBarPanel() {
        let open = ["-ChronoOpenMenuBarPanel", "YES"]
        let memory = ["-ChronoInMemoryStore", "YES"]
        #expect(AppConfiguration(arguments: memory + open).opensMenuBarPanel)
        #expect(AppConfiguration(arguments: open).opensMenuBarPanel == false)
        #expect(AppConfiguration(arguments: memory).opensMenuBarPanel == false)
    }
}
