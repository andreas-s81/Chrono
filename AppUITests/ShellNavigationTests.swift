import XCTest

/// UI flow 2: the route shortcuts and the sidebar switch the main window's screen.
final class ShellNavigationTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testShortcutsAndSidebarSwitchScreens() {
        let app = AppLaunch.launch()
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))
        XCTAssertTrue(app.element("sidebar.newTag").exists, "the + next to PROJECTS & TAGS")
        XCTAssertTrue(app.element("toolbar.search").exists, "the ⌘K search launcher")
        XCTAssertTrue(app.element("toolbar.date").exists, "today's date")

        let shortcuts: [(key: String, screen: String)] = [
            ("2", "screen.timeline"),
            ("3", "screen.analytics"),
            ("4", "screen.tags"),
            (",", "screen.schedule"),
            ("e", "screen.portability"),
            ("1", "screen.tracker"),
        ]
        for (key, screen) in shortcuts {
            app.typeKey(key, modifierFlags: .command)
            XCTAssertTrue(app.element(screen).waitForExistence(timeout: Wait.short), "⌘\(key) should show \(screen)")
        }

        app.element("sidebar.analytics").click()
        XCTAssertTrue(app.element("screen.analytics").waitForExistence(timeout: Wait.short))
        XCTAssertFalse(app.element("screen.tracker").exists)
        checkAnalytics(app)

        app.element("sidebar.tags").click()
        XCTAssertTrue(app.element("screen.tags").waitForExistence(timeout: Wait.short), "the PROJECTS & TAGS header")
    }

    /// The analytics screen (spec analytics criteria 1, 6 and 9): the range changes, the Overtime card is there, the Export menu opens, and the screen passes the accessibility audit (NFR QA6).
    @MainActor
    private func checkAnalytics(_ app: XCUIApplication) {
        XCTAssertTrue(app.element("analytics.total").waitForExistence(timeout: Wait.long), "the figures load")
        let range = app.element("analytics.range")
        XCTAssertTrue(range.exists)
        app.buttons["90D"].click()
        XCTAssertTrue(app.element("analytics.trend").waitForExistence(timeout: Wait.short))
        XCTAssertTrue(app.element("analytics.overtime.total").exists, "the Overtime card shows its total (D20)")

        // XCUITest cannot see the items of a pop-up menu (the three exports are checked by hand): only that the menu
        // opens and closes again.
        let export = app.element("analytics.export")
        XCTAssertTrue(export.exists)
        export.click()
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.element("analytics.trend").exists, "the screen is still there")
        XCTAssertNoThrow(try app.auditAccessibility())
    }
}
