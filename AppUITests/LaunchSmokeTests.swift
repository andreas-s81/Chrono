import XCTest

/// Smoke test: Chrono launches into its main window. Always uses the in-memory store so UI tests
/// never touch real user data.
final class LaunchSmokeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunchShowsMainWindowTitledChrono() {
        let app = XCUIApplication()
        app.launchArguments = ["-ChronoInMemoryStore", "YES"]
        app.launch()

        XCTAssertTrue(app.windows["Chrono"].waitForExistence(timeout: 10))
    }
}
