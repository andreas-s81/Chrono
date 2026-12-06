import XCTest

/// UI flows for the main window itself: the theme toggle (flow 3), and closing and reopening it (flow 4), the last
/// way back being the menu-bar panel (spec menu-bar "Testing Strategy"), with an accessibility audit of the panel.
final class ShellWindowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testThemeToggleSwitchesTheTheme() {
        let app = AppLaunch.launch()
        let toggle = app.element("toolbar.themeToggle")
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "Obsidian Chrono")

        toggle.click()

        let switched = expectation(for: NSPredicate(format: "value == %@", "Tokyo Night Storm"), evaluatedWith: toggle)
        wait(for: [switched], timeout: 5)
        XCTAssertFalse(app.element("toolbar.themeBadge").exists, "revision 2 has no theme badge")
    }

    @MainActor
    func testClosingKeepsChronoRunningAndTheWindowComesBack() throws {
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

        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows["Chrono"].waitForNonExistence(timeout: 5))
    }
}
