import ChronoCore
import Testing

@Suite("Log categories")
struct LogCategoryTests {
    @Test("The subsystem is the bundle identifier")
    func subsystem() {
        #expect(LogCategory.subsystem == "local.chrono.Chrono")
    }

    @Test("There is one category per module that logs, named after it")
    func categories() {
        #expect(
            LogCategory.allCases.map(\.rawValue) == [
                "app", "persistence", "design", "shell", "timer", "tags", "schedule", "tracker", "menu-bar", "timeline",
                "analytics", "data-portability", "automation",
            ])
    }

    @Test("Every category makes a logger", arguments: LogCategory.allCases)
    func makesLogger(category: LogCategory) {
        category.logger.debug("log category test")
        #expect(category.rawValue.isEmpty == false)
    }
}
