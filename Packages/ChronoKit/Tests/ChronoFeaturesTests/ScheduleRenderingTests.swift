import ChronoCore
import ChronoDesign
import SwiftUI
import Testing

@testable import ChronoFeatures

/// Draws the schedule views off-screen in both themes (spec schedule "Testing": rendering).
@MainActor
@Suite("Schedule rendering", .serialized, .timeLimit(.minutes(1)))
struct ScheduleRenderingTests {
    private static let size = CGSize(width: 1_280, height: 1_240)
    private static let narrow = CGSize(width: 680, height: 1_900)

    private func draw(_ harness: ScheduleHarness, named name: String, theme: ThemeID, size: CGSize = size) throws {
        let view = ScheduleScreen(model: harness.model, title: "Schedule & Workweek")
            .chronoTheme(.theme(for: theme)).frame(width: size.width, height: size.height)
        #expect(Offscreen.draw(view) == size)
        try Offscreen.writeGalleryPNG(view, named: "schedule-\(name)-\(theme.rawValue)", size: size)
    }

    /// Drawing holds the main actor for seconds, so waits here are generous.
    private static let patience = Duration.seconds(30)

    /// A screen with Bavaria saved and downloaded.
    private func withHolidays() async -> ScheduleHarness {
        let harness = ScheduleHarness()
        let model = harness.model
        await model.holidays.openCountryPicker()
        await model.chooseCountry("DE")
        await model.chooseSubdivision("DE-BY")
        await model.apply { $0.holidays.adjustsQuota = true }
        let following = Task { await model.holidays.follow("DE") }
        await eventually(within: Self.patience) {
            model.holidays.holidays.count == 8 && model.holidays.lastUpdated != nil
        }
        following.cancel()
        return harness
    }

    @Test("The screen draws with defaults, wide and narrow", arguments: ThemeID.allCases)
    func defaults(theme: ThemeID) throws {
        let harness = ScheduleHarness()
        try draw(harness, named: "defaults", theme: theme)
        try draw(harness, named: "narrow", theme: theme, size: Self.narrow)
    }

    @Test("Holidays, automation off, and the failed refresh", arguments: ThemeID.allCases)
    func states(theme: ThemeID) async throws {
        let harness = await withHolidays()
        try draw(harness, named: "holidays", theme: theme)

        await harness.model.apply { $0.automation.isEnabled = false }
        harness.model.tab = .breaks
        try draw(harness, named: "automation-off", theme: theme)
        harness.model.tab = .workweek

        let running = Task { await harness.model.holidays.run() }
        defer { running.cancel() }
        harness.source.fail(with: .offline)
        await harness.model.holidays.refresh(countryCode: "DE")
        await eventually(within: Self.patience) { harness.model.holidays.status == .failed }
        try draw(harness, named: "failed", theme: theme)
    }

    @Test(
        "The dialogs draw, with a flexible week that doesn't add up and a lunch outside the window",
        arguments: ThemeID.allCases)
    func dialogs(theme: ThemeID) async throws {
        let model = ScheduleHarness().model
        model.configureWorkweek()
        let workweek = try #require(model.workweekEditor)
        workweek.value.setFlexible(true, firstWeekday: 2)
        workweek.value.setHours(.hours(3), for: .friday)
        #expect(workweek.issue != nil)
        model.configureLunch()
        let lunch = try #require(model.lunchEditor)
        lunch.rule.start = TimeOfDay(hour: 20)
        #expect(lunch.issue != nil)

        for (name, view) in [
            ("workweek", AnyView(WorkweekDialog(editor: workweek))), ("lunch", AnyView(LunchDialog(editor: lunch))),
        ] {
            let size = CGSize(width: 560, height: 760)
            let themed = view.chronoTheme(.theme(for: theme)).frame(width: size.width, height: size.height)
            #expect(Offscreen.draw(themed) == size)
            try Offscreen.writeGalleryPNG(themed, named: "schedule-dialog-\(name)-\(theme.rawValue)", size: size)
        }
    }

    @Test("The footer draws while running and on a day off", arguments: ThemeID.allCases)
    func footer(theme: ThemeID) async throws {
        let stores = InMemoryStores().stores
        let time = ManualTimeSource(december(7, 15))
        try await stores.activeSession.save(ActiveSession(title: "", firstStartedAt: december(7, 8, 20)))
        let model = WorkTargetViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: scheduleCalendar),
            days: ManualDayChangeSource(), time: time, calendar: scheduleCalendar)
        let following = Task { await model.run() }
        defer { following.cancel() }
        await eventually(within: Self.patience) { model.isRunning && model.target > .zero }

        let view = WorkTargetCard(model: model).chronoTheme(.theme(for: theme)).frame(width: 224)
        #expect(Offscreen.draw(view).width == 224)
        try Offscreen.writeGalleryPNG(
            view, named: "schedule-footer-\(theme.rawValue)", size: CGSize(width: 224, height: 64))
    }
}
