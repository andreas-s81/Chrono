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
        model.selectCountry("DE")
        model.selectSubdivision("DE-BY")
        model.draft.holidays.adjustsQuota = true
        await model.save()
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

    @Test("Holidays, a flexible week that doesn't add up, and automation off", arguments: ThemeID.allCases)
    func states(theme: ThemeID) async throws {
        let harness = await withHolidays()
        try draw(harness, named: "holidays", theme: theme)

        harness.model.draft.setFlexible(true, firstWeekday: 2)
        harness.model.draft.setHours(.hours(3), for: .friday)
        harness.model.draft.automation.isEnabled = false
        #expect(harness.model.issue != nil)
        try draw(harness, named: "flexible", theme: theme)

        let running = Task { await harness.model.holidays.run() }
        defer { running.cancel() }
        harness.source.fail(with: .offline)
        await harness.model.holidays.refresh(countryCode: "DE")
        await eventually(within: Self.patience) { harness.model.holidays.status == .failed }
        try draw(harness, named: "failed", theme: theme)
    }

    @Test("The footer draws while running and on a day off", arguments: ThemeID.allCases)
    func footer(theme: ThemeID) async throws {
        let stores = InMemoryStores().stores
        let time = ManualTimeSource(december(7, 15))
        try await stores.activeSession.save(ActiveSession(title: "", firstStartedAt: december(7, 8, 20)))
        let model = FocusTargetViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: scheduleCalendar),
            days: ManualDayChangeSource(), time: time, calendar: scheduleCalendar)
        let following = Task { await model.run() }
        defer { following.cancel() }
        await eventually(within: Self.patience) { model.isRunning && model.target > .zero }

        let view = FocusTargetCard(model: model).chronoTheme(.theme(for: theme)).frame(width: 224)
        #expect(Offscreen.draw(view).width == 224)
        try Offscreen.writeGalleryPNG(
            view, named: "schedule-footer-\(theme.rawValue)", size: CGSize(width: 224, height: 64))
    }
}
