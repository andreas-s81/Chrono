import XCTest

/// UI flow over the Settings screen: every change applies at once, the workweek and the lunch rule through their
/// dialogs, and the sidebar's Work Target follows (spec schedule D1, criteria 2, 4, 8 and 9), with an accessibility
/// audit (NFR QA6). The in-memory app uses fakes, so nothing goes online and no permission is asked.
final class ScheduleFlowTests: XCTestCase {
    /// A scroll that reaches the end of the Settings screen.
    private static let toTheEnd: CGFloat = 1_000

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testTheWorkweekDialogAndInstantHolidayRegion() throws {
        // A fixed language, so durations and numbers read the same on every Mac.
        let app = AppLaunch.launch(["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))
        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(app.element("screen.schedule").waitForExistence(timeout: Wait.short), "⌘, opens the schedule")
        let configure = app.element("schedule.workweek.configure")
        XCTAssertTrue(configure.waitForExistence(timeout: Wait.short))
        XCTAssertFalse(app.element("schedule.save").exists, "there is no Save button")

        // The clock starts on a Wednesday (AppLaunch): 37.5 hours over five working days.
        let footer = app.element("schedule.footer")
        let applied = NSPredicate(format: "value CONTAINS %@", "/ 7h 30m")
        configure.click()
        app.element("schedule.preset.2250").click()
        let note = app.element("schedule.dialog.note")
        let previews = NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@", "7.5h/day avg", "7.5h/day avg")
        wait(for: [XCTNSPredicateExpectation(predicate: previews, object: note)], timeout: Wait.short)
        app.typeKey("1", modifierFlags: .command)
        XCTAssertTrue(app.element("schedule.dialog.apply").exists, "the open dialog holds the window")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(configure.waitForExistence(timeout: Wait.short))
        XCTAssertFalse(applied.evaluate(with: footer), "Esc stores nothing")

        configure.click()
        app.element("schedule.preset.2250").click()
        app.element("schedule.dialog.apply").click()
        wait(for: [XCTNSPredicateExpectation(predicate: applied, object: footer)], timeout: Wait.short)
        try app.auditAccessibility()

        // The region list comes from the country's data, which is fetched as soon as the country is picked and
        // stored (D17 b); the region is stored as it is chosen.
        chooseGermany(in: app)
        let status = app.element("schedule.holidays.status")
        let updated = NSPredicate(format: "value BEGINSWITH %@", "Updated")
        wait(for: [XCTNSPredicateExpectation(predicate: updated, object: status)], timeout: Wait.short)
        chooseBavaria(in: app)
        try app.auditAccessibility()
    }

    @MainActor
    func testTheLunchDialogAppliesItsRule() throws {
        let app = AppLaunch.launch(["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))
        app.typeKey(",", modifierFlags: .command)
        let breaks = app.element("schedule.tab.breaks")
        XCTAssertTrue(breaks.waitForExistence(timeout: Wait.short))
        breaks.click()
        app.element("schedule.lunch.configure").click()
        let longer = app.element("schedule.lunch.threshold.360")
        XCTAssertTrue(longer.waitForExistence(timeout: Wait.short), "the dialog shows the threshold chips")
        try app.auditAccessibility(behindSheet: true)
        longer.click()
        app.element("schedule.lunch.deduction.30").click()
        app.element("schedule.dialog.apply").click()

        let summary = app.staticTexts["Deduct 30m after 6.0 continuous hours"]
        XCTAssertTrue(summary.waitForExistence(timeout: Wait.short), "the row shows the applied rule")
    }

    /// Launch at Login (spec menu-bar D18) against the in-memory launch's fake: off at first, on after a click.
    @MainActor
    func testLaunchAtLoginSwitches() throws {
        let app = AppLaunch.launch(["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))
        app.typeKey(",", modifierFlags: .command)
        let general = app.element("schedule.tab.general")
        XCTAssertTrue(general.waitForExistence(timeout: Wait.short))
        general.click()
        let launch = app.element("menubar.launchAtLogin")
        XCTAssertTrue(launch.waitForExistence(timeout: Wait.short), "the System & Shortcuts card has the switch")
        XCTAssertEqual(launch.value as? Int, 0, "off by default")
        // The card ends below the window on a smaller display: bring the switch into view, or the click lands outside.
        app.element("screen.schedule").scroll(byDeltaX: 0, deltaY: -Self.toTheEnd)
        launch.click()
        let on = NSPredicate(format: "value == 1")
        wait(for: [XCTNSPredicateExpectation(predicate: on, object: launch)], timeout: Wait.short)
        try app.auditAccessibility()
    }

    @MainActor
    private func chooseGermany(in app: XCUIApplication) {
        app.element("schedule.tab.holidays").click()
        app.element("schedule.country").click()
        let germany = app.element("schedule.country.DE")
        XCTAssertTrue(germany.waitForExistence(timeout: Wait.short), "the picker lists the countries")
        germany.click()
    }

    @MainActor
    private func chooseBavaria(in app: XCUIApplication) {
        let region = app.element("schedule.region")
        XCTAssertTrue(region.waitForExistence(timeout: Wait.short), "Germany has regions")
        region.click()
        let bavaria = app.menuItems["Bavaria (DE-BY)"].firstMatch
        XCTAssertTrue(bavaria.waitForExistence(timeout: Wait.short), "the fetched data lists Bavaria")
        bavaria.click()
    }
}
