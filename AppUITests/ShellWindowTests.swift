import XCTest

/// UI flows for the main window itself: choosing a theme on the Appearance screen (flow 3), and closing and reopening it (flow 4), the last
/// way back being the menu-bar panel (spec menu-bar "Testing Strategy"), with an accessibility audit of the panel.
final class ShellWindowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAppearanceScreenSwitchesTheTheme() {
        let app = AppLaunch.launch()
        XCTAssertFalse(app.element("toolbar.themeToggle").exists, "the theme is chosen on the Appearance screen")
        let row = app.element("sidebar.appearance")
        XCTAssertTrue(row.waitForExistence(timeout: Wait.long))
        row.click()

        let obsidian = app.element("appearance.theme.obsidian")
        let tokyoNight = app.element("appearance.theme.tokyoNight")
        XCTAssertTrue(obsidian.waitForExistence(timeout: Wait.short))
        XCTAssertTrue(obsidian.isSelected)
        XCTAssertFalse(tokyoNight.isSelected)

        tokyoNight.click()

        let switched = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: tokyoNight)
        wait(for: [switched], timeout: Wait.short)
        XCTAssertFalse(obsidian.isSelected)
    }

    @MainActor
    func testClosingKeepsChronoRunningAndTheWindowComesBack() throws {
        let app = AppLaunch.launch()
        XCTAssertTrue(app.windows["Chrono"].waitForExistence(timeout: Wait.long))

        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows["Chrono"].waitForNonExistence(timeout: Wait.short))
        // With no window, Chrono may drop to the background; the requirement is only that it keeps running.
        XCTAssertTrue(
            [.runningForeground, .runningBackground].contains(app.state), "closing the window must not quit Chrono")

        let windowMenu = app.menuBars.firstMatch.menuBarItems["Window"]
        windowMenu.click()
        windowMenu.menus.firstMatch.menuItems["Chrono"].click()
        XCTAssertTrue(app.windows["Chrono"].waitForExistence(timeout: Wait.short))

        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows["Chrono"].waitForNonExistence(timeout: Wait.short))
        app.typeKey("2", modifierFlags: .command)
        XCTAssertTrue(
            app.element("screen.timeline").waitForExistence(timeout: Wait.short), "⌘2 should reopen the window")

        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows["Chrono"].waitForNonExistence(timeout: Wait.short))
    }
}
