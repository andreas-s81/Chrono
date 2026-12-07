import XCTest

/// `chrono://` links (spec automation D10, D15). XCUITest cannot open a custom scheme reliably, so each launch hands
/// one link to the handler with `-ChronoOpenURL`.
final class AutomationFlowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAStartLinkStartsANamedSession() throws {
        let app = AppLaunch.launch(["-ChronoOpenURL", "chrono://start?title=Review"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))
        expect(app.element("tracker.toggle"), toBeLabelled: "Pause")
        let named = NSPredicate(format: "value == %@", "Review")
        wait(
            for: [XCTNSPredicateExpectation(predicate: named, object: app.element("tracker.title"))],
            timeout: Wait.short)
        try app.auditAccessibility()
    }

    @MainActor
    func testAStopLinkLogsTheSession() throws {
        let app = AppLaunch.launch(["-ChronoSeedSessionMinutes", "5", "-ChronoOpenURL", "chrono://stop"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))
        expect(app.element("tracker.toggle"), toBeLabelled: "Start")
        let rows = app.descendants(matching: .any).matching(identifier: "tracker.row.edit")
        wait(
            for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == 1"), object: rows)],
            timeout: Wait.short)
    }

    /// The Nudges card (D13): a switch applies at once, with no Save, and the card passes the audit.
    @MainActor
    func testTheNudgesCardSwitchesApplyAtOnce() throws {
        let app = AppLaunch.launch(["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))
        app.typeKey(",", modifierFlags: .command)
        let breaks = app.element("schedule.tab.breaks")
        XCTAssertTrue(breaks.waitForExistence(timeout: Wait.short))
        breaks.click()
        let morning = app.element("automation.nudges.morning")
        XCTAssertTrue(morning.waitForExistence(timeout: Wait.short), "the Breaks & Nudges tab shows the Nudges card")
        let before = morning.value as? Int
        morning.click()
        let changed = NSPredicate(format: "value != %@", NSNumber(value: before ?? 1))
        wait(for: [XCTNSPredicateExpectation(predicate: changed, object: morning)], timeout: Wait.short)
        XCTAssertFalse(app.element("schedule.unsaved").exists, "the card saves on its own")
        try app.auditAccessibility()
    }

    @MainActor
    private func expect(_ element: XCUIElement, toBeLabelled label: String) {
        let labelled = NSPredicate(format: "exists == TRUE AND label == %@", label)
        wait(for: [XCTNSPredicateExpectation(predicate: labelled, object: element)], timeout: Wait.short)
    }
}
