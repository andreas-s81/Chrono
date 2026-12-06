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

    @Test(
        "The Days Off card draws with ranges and counts, and its sheet with the preview and the warning",
        arguments: ThemeID.allCases)
    func daysOff(theme: ThemeID) async throws {
        let harness = ScheduleHarness()
        let model = harness.model.daysOff
        try await harness.stores.entries.insert(
            TimeEntry(title: "Work", startedAt: december(8, 9), endedAt: december(8, 12), activeDuration: .hours(3)))
        let following = Task { await model.run() }
        defer { following.cancel() }
        model.kind = .vacation
        model.from = december(7, 12)
        model.to = december(18, 12)
        await model.refreshPlan()
        await model.add()
        model.kind = .timeOffInLieu
        model.from = december(21, 12)
        model.to = december(21, 12)
        await model.refreshPlan()
        await model.add()
        await eventually(within: Self.patience) { model.rows.count == 2 }

        let card = DaysOffCard(model: model).chronoTheme(.theme(for: theme)).frame(width: 340)
        #expect(Offscreen.draw(card).width == 340)
        try Offscreen.writeGalleryPNG(
            card, named: "schedule-daysoff-\(theme.rawValue)", size: CGSize(width: 340, height: 300))

        model.kind = .sick
        model.from = december(7, 12)
        model.to = december(13, 12)
        await model.refreshPlan()
        let sheet = DaysOffSheet(model: model).chronoTheme(.theme(for: theme))
        let size = CGSize(width: 520, height: 300)
        #expect(Offscreen.draw(sheet.frame(width: size.width, height: size.height)) == size)
        try Offscreen.writeGalleryPNG(
            sheet.frame(width: size.width, height: size.height), named: "schedule-daysoff-sheet-\(theme.rawValue)",
            size: size)
    }
}
