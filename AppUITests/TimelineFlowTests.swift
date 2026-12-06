import XCTest

/// The timeline (spec timeline "Testing Strategy"): ⌘2, add a preset, select its block, open and save the editor,
/// switch to Month, open a day, with an accessibility audit (NFR QA6). Not yet run: written while the screen was
/// locked (see tasks/decisions-autonomous.md).
final class TimelineFlowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testPresetEditorAndMonth() throws {
        let app = AppLaunch.launch(["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: 10))
        app.typeKey("2", modifierFlags: .command)
        XCTAssertTrue(app.element("screen.timeline").waitForExistence(timeout: 5), "⌘2 shows the timeline")
        let blocks = app.descendants(matching: .any).matching(identifier: "timeline.block")
        XCTAssertEqual(blocks.count, 0)

        app.element("timeline.preset.0").click()
        expect(blocks, toNumber: 1)
        XCTAssertTrue(app.element("timeline.inspector.edit").waitForExistence(timeout: 5), "the new entry is selected")
        blocks.element(boundBy: 0).click()
        try app.auditAccessibility()

        app.element("timeline.inspector.edit").click()
        let save = app.element("tracker.editor.save")
        XCTAssertTrue(save.waitForExistence(timeout: 5), "Edit opens the tracker's editor")
        save.click()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))

        app.buttons["Month"].click()
        XCTAssertTrue(app.element("timeline.monthDay").waitForExistence(timeout: 5), "Month shows the days")
        try app.auditAccessibility()
        // The audit scrolls the grid, so the first days may sit under the toolbar: take one in the middle.
        let days = app.descendants(matching: .any).matching(identifier: "timeline.monthDay")
        days.matching(NSPredicate(format: "label CONTAINS ' 15, '")).firstMatch.click()
        XCTAssertTrue(app.element("timeline.monthDay").waitForNonExistence(timeout: 5), "a day opens in Day view")
        try app.auditAccessibility()
    }

    @MainActor
    private func expect(_ query: XCUIElementQuery, toNumber count: Int) {
        let counted = NSPredicate(format: "count == %d", count)
        wait(for: [XCTNSPredicateExpectation(predicate: counted, object: query)], timeout: 5)
    }
}
