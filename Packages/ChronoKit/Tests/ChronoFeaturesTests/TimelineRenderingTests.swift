import AppKit
import ChronoCore
import ChronoDesign
import SwiftUI
import Testing

@testable import ChronoFeatures

/// Draws the timeline off-screen in both themes (spec timeline "Testing": rendering).
@MainActor
@Suite("Timeline rendering", .serialized, .timeLimit(.minutes(2)))
struct TimelineRenderingTests {
    private static let size = CGSize(width: 1_056, height: 820)
    private static let narrow = CGSize(width: 700, height: 1_300)
    private static let patience = Duration.seconds(30)

    private func draw(_ model: TimelineViewModel, named name: String, theme: ThemeID, size: CGSize = size) throws {
        let view = TimelineScreen(model: model)
            .chronoTheme(.theme(for: theme)).frame(width: size.width, height: size.height)
        #expect(Offscreen.draw(view) == size)
        try Offscreen.writeGalleryPNG(view, named: "timeline-\(name)-\(theme.rawValue)", size: size)
    }

    /// A busy week: tagged entries, a pause, two that overlap and one the same day apart.
    private func busyWeek(_ harness: TimelineHarness) async throws {
        let pause = Pause(startedAt: december(7, 10, 30), endedAt: december(7, 11), kind: .manual)
        try await harness.stores.entries.insert(
            ManualEntry.entry(
                title: "Design review", startedAt: december(7, 9), endedAt: december(7, 12),
                tagIDs: [harness.tag.id], notes: "Tokens and spacing\nSecond line", pauses: [pause]))
        _ = try await harness.insert("Standup", day: 7, from: (13, 0), to: (13, 30), tags: [harness.other.id])
        _ = try await harness.insert("Inbox", day: 8, from: (8, 0), to: (9, 30))
        _ = try await harness.insert("Build", day: 8, from: (9, 0), to: (11, 0), tags: [harness.tag.id])
        _ = try await harness.insert("Plan", day: 9, from: (9, 0), to: (10, 0), tags: [harness.other.id])
    }

    @Test(
        "The week draws empty, busy, with a selection, running and with the weekend open", arguments: ThemeID.allCases)
    func week(theme: ThemeID) async throws {
        let harness = try await TimelineHarness()
        try draw(harness.model, named: "empty", theme: theme)

        try await busyWeek(harness)
        let following = await harness.following()
        defer { following.cancel() }
        await eventually(within: Self.patience) { harness.model.rows.count == 5 }
        try draw(harness.model, named: "week", theme: theme)

        harness.model.selection = try #require(harness.model.rows.first { $0.title == "Build" }).id
        try draw(harness.model, named: "selected", theme: theme)
        try draw(harness.model, named: "narrow", theme: theme, size: Self.narrow)

        harness.model.toggleFilter(harness.other.id)
        harness.model.isWeekendOpened = true
        try draw(harness.model, named: "filtered", theme: theme)

        harness.controls.setTitle("Writing the spec")
        await harness.controls.start()
        await eventually(within: Self.patience) { harness.controls.session != nil && harness.model.rows.count == 6 }
        harness.time.now = december(9, 15, 20)
        harness.model.selection = .session
        try draw(harness.model, named: "running", theme: theme)
    }

    @Test("The grid opens at the morning, at the earliest block or an hour before the core window, not at midnight")
    func opensAtTheMorning() async throws {
        let harness = try await TimelineHarness()
        try await busyWeek(harness)
        let following = await harness.following()
        defer { following.cancel() }
        await eventually(within: Self.patience) { harness.model.rows.count == 5 }
        let view = TimelineScreen(model: harness.model)
            .chronoTheme(.theme(for: .obsidian)).frame(width: Self.size.width, height: Self.size.height)
        let window = Offscreen.window(view, size: Self.size)
        defer { window.close() }

        let scroller = try #require(
            window.contentView?.descendants(of: NSScrollView.self).first {
                $0.documentView.map { $0.frame.height > Self.size.height } ?? false
            })
        await eventually(within: Self.patience) { scroller.contentView.bounds.origin.y > 0 }
        let hourHeight = GridLayout.hourHeight(zoomStep: harness.model.zoomStep)
        #expect(abs(scroller.contentView.bounds.origin.y - hourHeight * 8) < 1)
    }

    @Test("Day and month draw", arguments: ThemeID.allCases)
    func dayAndMonth(theme: ThemeID) async throws {
        let harness = try await TimelineHarness()
        try await busyWeek(harness)
        let following = await harness.following()
        defer { following.cancel() }
        await eventually(within: Self.patience) { harness.model.rows.count == 5 }

        harness.model.show(.day)
        try draw(harness.model, named: "day", theme: theme)
        harness.model.show(.month)
        try draw(harness.model, named: "month", theme: theme)
    }

    @Test("Days off draw in the week, the breakdown and the month", arguments: ThemeID.allCases)
    func daysOff(theme: ThemeID) async throws {
        let harness = try await TimelineHarness()
        try await busyWeek(harness)
        try await harness.stores.daysOff.setDaysOff(.vacation, for: [DayKey(year: 2026, month: 12, day: 10)])
        try await harness.stores.daysOff.setDaysOff(.timeOffInLieu, for: [DayKey(year: 2026, month: 12, day: 11)])
        let following = await harness.following()
        defer { following.cancel() }
        await eventually(within: Self.patience) {
            harness.model.dayOff(on: DayKey(year: 2026, month: 12, day: 11)) == .timeOffInLieu
                && harness.model.rows.count == 5
        }
        try draw(harness.model, named: "daysoff-week", theme: theme)
        harness.model.select(day: DayKey(year: 2026, month: 12, day: 10))
        try draw(harness.model, named: "daysoff-selected", theme: theme)
        harness.model.show(.month)
        try draw(harness.model, named: "daysoff-month", theme: theme)
    }

    @Test(
        "The Days Off card draws with ranges and counts, and its sheet with the preview and the warning",
        arguments: ThemeID.allCases)
    func daysOffCardAndSheet(theme: ThemeID) async throws {
        let harness = try await TimelineHarness()
        let model = harness.model.daysOff
        try await harness.stores.entries.insert(
            TimeEntry(title: "Work", startedAt: december(8, 9), endedAt: december(8, 12), activeDuration: .hours(3)))
        let following = Task { await model.run(year: 2026) }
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

        let card = DaysOffCard(model: model, year: 2026) { _ in }.chronoTheme(.theme(for: theme)).frame(width: 300)
        #expect(Offscreen.draw(card).width == 300)
        try Offscreen.writeGalleryPNG(
            card, named: "timeline-daysoff-card-\(theme.rawValue)", size: CGSize(width: 300, height: 200))

        model.kind = .sick
        model.from = december(7, 12)
        model.to = december(13, 12)
        await model.refreshPlan()
        let sheet = DaysOffSheet(model: model).chronoTheme(.theme(for: theme))
        let size = CGSize(width: 520, height: 300)
        #expect(Offscreen.draw(sheet.frame(width: size.width, height: size.height)) == size)
        try Offscreen.writeGalleryPNG(
            sheet.frame(width: size.width, height: size.height), named: "timeline-daysoff-sheet-\(theme.rawValue)",
            size: size)
    }

    @Test("The editor sheet opens over the screen with a dragged span")
    func dragSheet() async throws {
        let harness = try await TimelineHarness()
        harness.model.endDrag(on: DayKey(year: 2026, month: 12, day: 8), from: 14, to: 16.5)
        let editor = try #require(harness.model.editor)
        #expect(editor.title.isEmpty)
        #expect(harness.model.isEditorOpen)
    }
}

extension NSView {
    func descendants<View: NSView>(of type: View.Type) -> [View] {
        subviews.flatMap { ($0 as? View).map { [$0] } ?? [] + $0.descendants(of: type) }
    }
}
