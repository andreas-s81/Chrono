import ChronoFeatures
import Testing

@Suite("StartupFailure")
struct StartupFailureTests {
    private let failure = StartupFailure(
        path: "/Users/me/Library/Containers/local.chrono.Chrono/Data/Library/Application Support/Chrono/chrono.sqlite",
        underlying: "SQLite error 26: file is not a database")

    @Test("Says plainly that the database couldn't be opened")
    func headline() {
        #expect(failure.headline == "Chrono can't open its database")
    }

    @Test("Names the file and promises it was left unchanged")
    func explanationNamesFileAndPromisesNoChange() {
        #expect(failure.explanation.contains(failure.path))
        #expect(failure.explanation.contains("Chrono didn't change it"))
    }

    @Test("Keeps the technical reason available as details")
    func detailsAreTheUnderlyingError() {
        #expect(failure.details == "SQLite error 26: file is not a database")
    }
}
