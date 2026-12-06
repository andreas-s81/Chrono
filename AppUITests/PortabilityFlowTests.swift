import XCTest

/// Backup & Export (spec data-portability "Testing Strategy"): ⌘E opens the screen, Run Backup Now adds a snapshot
/// to the history, choosing SQLite explains that the range and options don't apply, and the screen passes an
/// accessibility audit (NFR QA6). The in-memory app keeps its snapshots in a temporary folder of its own.
final class PortabilityFlowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testRunningABackupAndChoosingAFormat() throws {
        let app = AppLaunch.launch(["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))
        app.typeKey("e", modifierFlags: .command)
        XCTAssertTrue(
            app.element("screen.portability").waitForExistence(timeout: Wait.short), "⌘E opens Backup & Export")

        // The scheduler makes a daily snapshot at launch, so wait for the Manual one only Run Backup Now makes.
        app.element("portability.runNow").click()
        let manual = app.descendants(matching: .any).matching(identifier: "portability.row")
            .staticTexts.matching(NSPredicate(format: "label == 'Manual' OR value == 'Manual'")).firstMatch
        XCTAssertTrue(manual.waitForExistence(timeout: Wait.long), "Run Backup Now adds a Manual snapshot")

        let sqlite = app.buttons.matching(NSPredicate(format: "label CONTAINS 'SQLite'")).firstMatch
        XCTAssertTrue(sqlite.waitForExistence(timeout: Wait.short))
        sqlite.click()
        let note = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS 'always holds everything' OR value CONTAINS 'always holds everything'"))
        XCTAssertTrue(note.firstMatch.waitForExistence(timeout: Wait.short), "SQLite says the options don't apply")
        try app.auditAccessibility()
    }
}
