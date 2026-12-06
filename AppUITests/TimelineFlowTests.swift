import XCTest

/// The timeline (spec timeline "Testing Strategy"): ⌘2, add a preset, select its block, open and save the editor,
/// switch to Month, open a day, with an accessibility audit (NFR QA6).
final class TimelineFlowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testPresetAndEditor() throws {
        let app = launchTimelineWithEntry()
        let blocks = app.descendants(matching: .any).matching(identifier: "timeline.block")
        blocks.element(boundBy: 0).click()
        try app.auditAccessibility()

        saveSelectedEntry(in: app)
    }

    // The two Month tests are separate on purpose. The audit scrolls the grid and so does a click that has to bring a
    // day into view; a scrolled grid has its first days under the toolbar, and on a small display (the CI runner)
    // XCUITest then finds no hit point on it ("Unable to find hit point for ScrollView"). Neither test does both.

    @MainActor
    func testMonthAudit() throws {
        let app = launchTimelineWithEntry()
        saveSelectedEntry(in: app)
        app.buttons["Month"].click()
        XCTAssertTrue(app.element("timeline.monthDay").waitForExistence(timeout: 5), "Month shows the days")
        try app.auditAccessibility()
    }

    @MainActor
    func testMonthOpensDay() throws {
        let app = launchTimelineWithEntry()
        saveSelectedEntry(in: app)
        app.buttons["Month"].click()
        XCTAssertTrue(app.element("timeline.monthDay").waitForExistence(timeout: 5), "Month shows the days")
        // A day in the middle: the first ones can sit under the toolbar.
        let days = app.descendants(matching: .any).matching(identifier: "timeline.monthDay")
        days.matching(NSPredicate(format: "label CONTAINS ' 15, '")).firstMatch.click()
        XCTAssertTrue(app.element("timeline.monthDay").waitForNonExistence(timeout: 5), "a day opens in Day view")
        try app.auditAccessibility()
    }

    /// Launches on the timeline and adds the first preset, which selects the new entry.
    @MainActor
    private func launchTimelineWithEntry() -> XCUIApplication {
        let app = AppLaunch.launch(["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: 10))
        app.typeKey("2", modifierFlags: .command)
        XCTAssertTrue(app.element("screen.timeline").waitForExistence(timeout: 5), "⌘2 shows the timeline")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "timeline.block").count, 0)

        addPresetEntry(in: app)
        XCTAssertTrue(app.element("timeline.inspector.edit").waitForExistence(timeout: 5), "the new entry is selected")
        return app
    }

    /// Clicks the first quick preset. In a small window the presets sit below the fold, and XCUITest clicks the spot
    /// where the button was before its own scrolling settled, which can miss it. So the click is repeated until a
    /// block shows; the screen is not at fault, and an extra entry from a late first click does no harm here.
    @MainActor
    private func addPresetEntry(in app: XCUIApplication) {
        let blocks = app.descendants(matching: .any).matching(identifier: "timeline.block")
        for _ in 0..<3 {
            app.element("timeline.preset.0").click()
            if blocks.firstMatch.waitForExistence(timeout: 4) { return }
        }
        XCTFail("The preset made no entry after three clicks")
    }

    /// Opens the selected entry in the tracker's editor and saves it, which also leaves the timeline as a plain screen.
    @MainActor
    private func saveSelectedEntry(in app: XCUIApplication) {
        app.element("timeline.inspector.edit").click()
        let save = app.element("tracker.editor.save")
        XCTAssertTrue(save.waitForExistence(timeout: 5), "Edit opens the tracker's editor")
        save.click()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))
    }
}
