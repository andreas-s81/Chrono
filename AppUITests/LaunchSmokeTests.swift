import XCTest

/// Smoke test: Chrono launches into its main window. `AppLaunch` uses the in-memory store, so UI tests
/// never touch real user data.
final class LaunchSmokeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunchShowsMainWindowTitledChrono() {
        let app = AppLaunch.launch()

        XCTAssertTrue(app.windows["Chrono"].waitForExistence(timeout: 10))
    }
}
