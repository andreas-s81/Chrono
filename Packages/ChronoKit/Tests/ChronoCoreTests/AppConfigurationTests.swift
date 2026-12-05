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
}
