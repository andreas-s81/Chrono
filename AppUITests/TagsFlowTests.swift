import XCTest

/// UI flow over the tags module: create a tag from anywhere with ⌘T, then archive it and bring it back (spec tags
/// criteria 2, 5 and 8), with an accessibility audit of the screen and the sheet (NFR QA6).
final class TagsFlowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testCreateArchiveAndUnarchiveATag() throws {
        let app = AppLaunch.launch()
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))

        app.typeKey("t", modifierFlags: .command)
        let name = app.element("tags.sheet.name")
        XCTAssertTrue(name.waitForExistence(timeout: Wait.short), "⌘T opens the create sheet")
        XCTAssertTrue(app.element("screen.tags").exists, "on the Projects & Tags screen")

        name.click()
        name.typeText("#deep work")
        app.element("tags.sheet.code").click()
        app.element("tags.sheet.code").typeText("dw")
        app.element("tags.sheet.target").click()
        app.element("tags.sheet.target").typeText("4")
        app.typeKey(.return, modifierFlags: [])

        XCTAssertTrue(
            app.element("tags.card.deep-work").waitForExistence(timeout: Wait.short), "↵ saves; the card shows")
        let row = app.element("sidebar.tag.deep-work")
        XCTAssertTrue(row.waitForExistence(timeout: Wait.short), "and the sidebar row")
        XCTAssertFalse(name.exists, "the sheet closed")
        try app.auditAccessibility()

        app.element("sidebar.newTag").click()
        XCTAssertTrue(name.waitForExistence(timeout: Wait.short), "the sidebar + opens the sheet too")
        try app.auditAccessibility(behindSheet: true)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(name.waitForNonExistence(timeout: Wait.short), "Esc closes it without saving")

        archiveAndUnarchive(in: app, row: row)
    }

    @MainActor
    private func archiveAndUnarchive(in app: XCUIApplication, row: XCUIElement) {
        app.element("tags.menu.deep-work").click()
        app.menuItems["Archive"].firstMatch.click()
        XCTAssertTrue(row.waitForNonExistence(timeout: Wait.short), "an archived tag leaves the sidebar")
        XCTAssertTrue(app.element("tags.card.deep-work").waitForNonExistence(timeout: Wait.short), "and the grid")

        app.element("tags.showArchived").click()
        XCTAssertTrue(
            app.element("tags.card.deep-work").waitForExistence(timeout: Wait.short), "Show Archived brings it back")
        app.element("tags.menu.deep-work").click()
        app.menuItems["Unarchive"].firstMatch.click()
        XCTAssertTrue(row.waitForExistence(timeout: Wait.short), "Unarchive puts it back")
    }
}
