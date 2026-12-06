import XCTest

/// The command palette (spec command-palette "Testing Strategy"): ⌘N makes an entry, ⌘K and "tags" go to Projects
/// & Tags, ⌘K again finds the entry and opens it in the tracker's editor, with an accessibility audit (NFR QA6)
/// while the palette is open.
final class PaletteFlowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testFindingAScreenAndAnEntry() throws {
        let app = AppLaunch.launch(["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: 10))

        app.typeKey("n", modifierFlags: .command)
        let save = app.element("tracker.editor.save")
        XCTAssertTrue(save.waitForExistence(timeout: 5), "⌘N opens the editor")
        save.click()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))

        app.typeKey("k", modifierFlags: .command)
        let field = app.element("palette.field")
        XCTAssertTrue(field.waitForExistence(timeout: 5), "⌘K opens the palette")
        app.typeText("tags")
        try app.auditAccessibility(behindSheet: true)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.element("screen.tags").waitForExistence(timeout: 5), "Return goes to Projects & Tags")
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))

        app.typeKey("k", modifierFlags: .command)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let entry = app.descendants(matching: .any).matching(identifier: "palette.row.entry").firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 5), "the entry made with ⌘N is listed")
        entry.click()
        let cancel = app.element("tracker.editor.cancel")
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "choosing an entry opens it in the editor")
        cancel.click()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))

        app.typeKey("k", modifierFlags: .command)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "Esc closes the palette")
    }
}
