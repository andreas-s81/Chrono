import ChronoCore
import Foundation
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

    @Test("A URL to open at launch is honoured only with the in-memory store (spec automation D15)")
    func openURL() {
        let memory = ["-ChronoInMemoryStore", "YES"]
        let url = ["-ChronoOpenURL", "chrono://start?title=Review"]
        #expect(AppConfiguration(arguments: memory + url).openURL == URL(string: "chrono://start?title=Review"))
        #expect(AppConfiguration(arguments: url).openURL == nil)
        #expect(AppConfiguration(arguments: memory).openURL == nil)
    }

    @Test("The clock start is a local time, honoured only with the in-memory store (spec foundation)")
    func clockStart() {
        let memory = ["-ChronoInMemoryStore", "YES"]
        let start = ["-ChronoClockStart", "2026-11-11T10:02"]
        let time = AppConfiguration(arguments: memory + start).clockStart
        #expect(time?.year == 2026 && time?.month == 11 && time?.day == 11)
        #expect(time?.hour == 10 && time?.minute == 2 && time?.timeZone == nil, "local: the zone is the app's")
        #expect(AppConfiguration(arguments: start).clockStart == nil)
        #expect(AppConfiguration(arguments: memory).clockStart == nil)
    }

    @Test(
        "A clock start that isn't a whole local time is ignored",
        arguments: ["2026-11-11", "2026-11-11T10:02:30", "2026-13-11T10:02", "2026-11-11T25:00", "soon", ""])
    func malformedClockStart(text: String) {
        let configuration = AppConfiguration(arguments: ["-ChronoInMemoryStore", "YES", "-ChronoClockStart", text])
        #expect(configuration.clockStart == nil)
    }
}
