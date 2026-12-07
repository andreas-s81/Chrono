import XCTest

/// Smoke test: Chrono launches into its main window, and into the menu-bar panel when asked to open it. `AppLaunch` uses the in-memory store, so UI tests
/// never touch real user data, and starts the clock at `AppLaunch.clockStart`, which the toolbar's date shows.
final class LaunchSmokeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// XCUITest cannot see the app's own status item, so the app opens the menu-bar panel at launch when asked
    /// (in-memory only; spec menu-bar D13, D16). The panel passes the accessibility audit, and Open Full Window
    /// closes it and shows the window. Clicking the window to close it first would close the panel too (a click
    /// elsewhere does), so the closed-window case stays with the Window menu and ⌘2 flow and the manual checks.
    @MainActor
    func testLaunchShowsMainWindowTitledChrono() throws {
        let app = AppLaunch.launch([
            "-ChronoOpenMenuBarPanel", "YES", "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ])

        XCTAssertTrue(app.windows["Chrono"].waitForExistence(timeout: Wait.long))
        let openWindow = app.element("menubar.openWindow")
        XCTAssertTrue(openWindow.waitForExistence(timeout: Wait.long), "the panel is open")
        try app.auditAccessibility()
        openWindow.click()
        XCTAssertTrue(openWindow.waitForNonExistence(timeout: Wait.short), "Open Full Window closes the panel")
        XCTAssertTrue(app.windows["Chrono"].exists, "and shows the window")

        // The clock starts at AppLaunch.clockStart, whatever the date of the run.
        let today = NSPredicate(format: "exists == TRUE AND value == %@", "Today, Nov 11")
        wait(
            for: [XCTNSPredicateExpectation(predicate: today, object: app.element("toolbar.date"))],
            timeout: Wait.long)
    }
}
