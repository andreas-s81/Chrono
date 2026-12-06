import XCTest

/// UI flow over the schedule module: change the weekly target and the holiday region, save, and see the sidebar's
/// Focus Target follow (spec schedule criteria 3, 4 and 9), with an accessibility audit (NFR QA6). The in-memory app
/// uses fakes, so nothing goes online and no permission is asked.
final class ScheduleFlowTests: XCTestCase {
    private static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testSavingTheWorkweekAndHolidayRegion() throws {
        // A fixed language, so durations and numbers read the same on every Mac.
        let app = AppLaunch.launch(["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
        XCTAssertTrue(app.element("screen.tracker").waitForExistence(timeout: Wait.long))
        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(app.element("screen.schedule").waitForExistence(timeout: Wait.short), "⌘, opens the schedule")
        let save = app.element("schedule.save")
        XCTAssertTrue(save.waitForExistence(timeout: Wait.short))
        XCTAssertFalse(save.isEnabled, "nothing to save yet")

        let target = makeTodayAWorkingDay(in: app)
        app.element("schedule.preset.2250").click()
        XCTAssertTrue(app.element("schedule.unsaved").waitForExistence(timeout: Wait.short))
        save.click()

        let footer = app.element("schedule.footer")
        let shows = NSPredicate(format: "value CONTAINS %@", "/ \(target)")
        wait(for: [XCTNSPredicateExpectation(predicate: shows, object: footer)], timeout: Wait.short)
        try app.auditAccessibility()

        try markTodayAsVacation(in: app, footer: footer, target: target)

        // The region list comes from the country's data, which is fetched as soon as the country is picked (spec
        // D17 e), so the region can be chosen before anything is saved.
        chooseGermany(in: app)
        let status = app.element("schedule.holidays.status")
        let updated = NSPredicate(format: "value BEGINSWITH %@", "Updated")
        wait(for: [XCTNSPredicateExpectation(predicate: updated, object: status)], timeout: Wait.short)
        chooseBavaria(in: app)
        XCTAssertTrue(app.element("schedule.unsaved").waitForExistence(timeout: Wait.short))
        save.click()
        try app.auditAccessibility()
    }

    /// Today as a vacation day: the footer names it, and removing the row brings the target back (spec schedule D26–D31 1, 8).
    @MainActor
    private func markTodayAsVacation(in app: XCUIApplication, footer: XCUIElement, target: String) throws {
        app.element("schedule.daysOff.add").click()
        XCTAssertTrue(
            app.element("schedule.daysOff.preview").waitForExistence(timeout: Wait.short),
            "the sheet says what it marks")
        app.element("schedule.daysOff.confirm").click()
        let vacation = NSPredicate(format: "value CONTAINS %@", "Vacation")
        wait(for: [XCTNSPredicateExpectation(predicate: vacation, object: footer)], timeout: Wait.short)
        try app.auditAccessibility()

        let remove = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "schedule.daysOff.remove.")).firstMatch
        remove.click()
        let back = NSPredicate(format: "value CONTAINS %@", "/ \(target)")
        wait(for: [XCTNSPredicateExpectation(predicate: back, object: footer)], timeout: Wait.short)
    }

    /// The Focus Target is zero on a day off, so a weekend run switches today on. Returns today's expected target for
    /// a 37.5 hour week spread evenly.
    @MainActor
    private func makeTodayAWorkingDay(in app: XCUIApplication) -> String {
        let weekday = Calendar(identifier: .gregorian).component(.weekday, from: .now)
        let isWeekend = weekday == 1 || weekday == 7
        guard isWeekend else { return "7h 30m" }
        app.element("schedule.day.\(Self.weekdays[weekday - 1])").click()
        return "6h 15m"
    }

    @MainActor
    private func chooseGermany(in app: XCUIApplication) {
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
