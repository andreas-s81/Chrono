import XCTest

/// The core loop (spec tracker "Testing Strategy"): type a title, pause and resume with Space, add a manual entry
/// with ⌘N, log with ⌘↩, start again and open a row in the editor, with an accessibility audit (NFR QA6). It also moves
/// the running session's start with the "Started" menu. The seeded
/// session lets the flow log one without waiting out the minimum.
final class TrackerFlowTests: XCTestCase {
    private static let seededMinutes = 5
    /// Early in the day the seeded session would start yesterday and not show in today's log.
    private static let earliestMinuteOfDay = 15

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testTheCoreLoop() throws {
        waitUntilTheSeededSessionStartsToday()
        let app = AppLaunch.launch([
            "-ChronoSeedSessionMinutes", String(Self.seededMinutes), "-AppleLanguages", "(en)", "-AppleLocale",
            "en_US",
        ])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))
        let toggle = app.element("tracker.toggle")
        expect(toggle, toBeLabelled: "Pause")

        // Spec session-start-edit: the "Started" menu moves the start, here 5 minutes earlier.
        let startMenu = app.element("tracker.startMenu")
        XCTAssertTrue(startMenu.waitForExistence(timeout: Wait.short))
        let startedBefore = startMenu.value as? String ?? ""
        startMenu.click()
        app.menuItems["Earlier by 5 min"].click()
        let moved = NSPredicate(format: "value != %@", startedBefore)
        wait(for: [XCTNSPredicateExpectation(predicate: moved, object: startMenu)], timeout: Wait.short)

        let field = app.element("tracker.title")
        field.click()
        field.typeText("Deep work")
        expect(toggle, toBeLabelled: "Pause")
        app.typeKey(.return, modifierFlags: [])

        app.typeKey(.space, modifierFlags: [])
        expect(toggle, toBeLabelled: "Resume")
        app.typeKey(.space, modifierFlags: [])
        expect(toggle, toBeLabelled: "Pause")

        // ⌘N while the seeded session runs: the default hour ends where that session started, so it overlaps no
        // entry. Later, right after a log, it would cover the logged entry and saving would cut it back (timeline
        // D7), or remove it, depending on the minute.
        let rows = app.descendants(matching: .any).matching(identifier: "tracker.row.edit")
        expect(rows, toNumber: 1)
        app.typeKey("n", modifierFlags: .command)
        let save = app.element("tracker.editor.save")
        XCTAssertTrue(save.waitForExistence(timeout: Wait.short), "⌘N opens the editor")
        save.click()
        expect(rows, toNumber: 2)

        app.typeKey(.return, modifierFlags: .command)
        expect(toggle, toBeLabelled: "Start")
        expect(rows, toNumber: 2)
        app.typeKey(.space, modifierFlags: [])
        expect(toggle, toBeLabelled: "Pause")
        expect(rows, toNumber: 3)

        rows.element(boundBy: 0).click()
        let cancel = app.element("tracker.editor.cancel")
        XCTAssertTrue(cancel.waitForExistence(timeout: Wait.short), "a row opens in the editor")
        try app.auditAccessibility(behindSheet: true)
        cancel.click()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: Wait.short))
        try app.auditAccessibility()
    }

    private func waitUntilTheSeededSessionStartsToday() {
        let calendar = Calendar.current
        guard
            let ready = calendar.date(
                byAdding: .minute, value: Self.earliestMinuteOfDay, to: calendar.startOfDay(for: .now)),
            ready > .now
        else { return }
        Thread.sleep(until: ready)
    }

    @MainActor
    private func expect(_ element: XCUIElement, toBeLabelled label: String) {
        let labelled = NSPredicate(format: "exists == TRUE AND label == %@", label)
        wait(for: [XCTNSPredicateExpectation(predicate: labelled, object: element)], timeout: Wait.short)
    }

    @MainActor
    private func expect(_ query: XCUIElementQuery, toNumber count: Int) {
        let counted = NSPredicate(format: "count == %d", count)
        wait(for: [XCTNSPredicateExpectation(predicate: counted, object: query)], timeout: Wait.short)
    }
}
