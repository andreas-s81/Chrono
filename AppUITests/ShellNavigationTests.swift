import XCTest

/// UI flow 2: the route shortcuts and the sidebar switch the main window's screen.
final class ShellNavigationTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testShortcutsAndSidebarSwitchScreens() {
        let app = AppLaunch.launch()
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: 10))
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
            XCTAssertTrue(app.element(screen).waitForExistence(timeout: 5), "⌘\(key) should show \(screen)")
        }

        app.element("sidebar.analytics").click()
        XCTAssertTrue(app.element("screen.analytics").waitForExistence(timeout: 5))
        XCTAssertFalse(app.element("screen.tracker").exists)

        app.element("sidebar.tags").click()
        XCTAssertTrue(app.element("screen.tags").waitForExistence(timeout: 5), "the PROJECTS & TAGS header")
    }
}
