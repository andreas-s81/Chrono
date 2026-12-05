import XCTest

/// UI flows for the main window itself: the theme toggle (flow 3), and closing and reopening it (flow 4).
final class ShellWindowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testThemeToggleSwitchesTheBadge() {
        let app = AppLaunch.launch()
        let badge = app.element("toolbar.themeBadge")
        XCTAssertTrue(badge.waitForExistence(timeout: 10))
        XCTAssertEqual(badge.label, "Obsidian")

        app.element("toolbar.themeToggle").click()

        let switched = expectation(for: NSPredicate(format: "label == %@", "Tokyo Night Storm"), evaluatedWith: badge)
        wait(for: [switched], timeout: 5)
    }

    @MainActor
    func testClosingKeepsChronoRunningAndTheWindowComesBack() {
        let app = AppLaunch.launch()
        XCTAssertTrue(app.windows["Chrono"].waitForExistence(timeout: 10))

        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows["Chrono"].waitForNonExistence(timeout: 5))
        // With no window, Chrono may drop to the background; the requirement is only that it keeps running.
        XCTAssertTrue(
            [.runningForeground, .runningBackground].contains(app.state), "closing the window must not quit Chrono")

        let windowMenu = app.menuBars.firstMatch.menuBarItems["Window"]
        windowMenu.click()
        windowMenu.menus.firstMatch.menuItems["Chrono"].click()
        XCTAssertTrue(app.windows["Chrono"].waitForExistence(timeout: 5))

        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows["Chrono"].waitForNonExistence(timeout: 5))
        app.typeKey("2", modifierFlags: .command)
        XCTAssertTrue(app.element("screen.timeline").waitForExistence(timeout: 5), "⌘2 should reopen the window")
    }
}
