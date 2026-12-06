import ChronoCore
import ChronoDesign
import SwiftUI
import Testing

@testable import ChronoFeatures

/// Draws the tracker off-screen in both themes (spec tracker "Testing": rendering).
@MainActor
@Suite("Tracker rendering", .serialized, .timeLimit(.minutes(1)))
struct TrackerRenderingTests {
    private static let size = CGSize(width: 1_280, height: 1_300)
    private static let narrow = CGSize(width: 680, height: 1_800)
    private static let sheet = CGSize(width: 520, height: 640)

    /// Drawing holds the main actor for seconds, so waits here are generous.
    private static let patience = Duration.seconds(30)

    private func draw(_ model: TrackerViewModel, named name: String, theme: ThemeID, size: CGSize = size) throws {
        let view = TrackerScreen(model: model) {}
            .chronoTheme(.theme(for: theme)).frame(width: size.width, height: size.height)
        #expect(Offscreen.draw(view) == size)
        try Offscreen.writeGalleryPNG(view, named: "tracker-\(name)-\(theme.rawValue)", size: size)
    }

    private func draw(_ editor: EntryEditorViewModel, named name: String, theme: ThemeID) async throws {
        await editor.load()
        let view = EntryEditorSheet(model: editor, calendar: scheduleCalendar, delete: name == "entry" ? {} : nil)
            .chronoTheme(.theme(for: theme)).frame(width: Self.sheet.width, height: Self.sheet.height)
        #expect(Offscreen.draw(view) == Self.sheet)
        try Offscreen.writeGalleryPNG(view, named: "tracker-editor-\(name)-\(theme.rawValue)", size: Self.sheet)
    }

    @Test("The screen draws idle and empty", arguments: ThemeID.allCases)
    func empty(theme: ThemeID) async throws {
        let harness = try await TrackerHarness()
        try draw(harness.model, named: "empty", theme: theme)
    }

    @Test("A sample day draws running, narrow and paused", arguments: ThemeID.allCases)
    func sampleDay(theme: ThemeID) async throws {
        let harness = try await TrackerHarness()
        let running = try await harness.loadSampleDay()
        defer { running.cancel() }
        await eventually(within: Self.patience) { harness.model.rows.count == 4 }
        harness.controls.setTitle("Refactoring the design system")
        await harness.controls.toggleTag(harness.tag.id)

        try draw(harness.model, named: "running", theme: theme)
        try draw(harness.model, named: "narrow", theme: theme, size: Self.narrow)

        await harness.controls.toggle()
        #expect(harness.controls.state == .paused)
        try draw(harness.model, named: "paused", theme: theme)
    }

    @Test("The editor draws for a new entry, an entry with a pause and the session", arguments: ThemeID.allCases)
    func editor(theme: ThemeID) async throws {
        let harness = try await TrackerHarness()
        harness.time.now = december(7, 18)
        harness.model.presentNewEntry()
        try await draw(try #require(harness.model.editor), named: "new", theme: theme)

        let pause = Pause(startedAt: december(7, 10), endedAt: december(7, 10, 30), kind: .idle)
        let entry = ManualEntry.entry(
            title: "Work", startedAt: december(7, 9), endedAt: december(7, 12), tagIDs: [harness.tag.id],
            notes: "Notes", pauses: [pause])
        harness.model.edit(.entry(entry))
        try await draw(try #require(harness.model.editor), named: "entry", theme: theme)

        await harness.controls.start()
        harness.model.edit(.session(try #require(harness.controls.session)))
        try await draw(try #require(harness.model.editor), named: "session", theme: theme)
    }

    @Test("The picker and the sidebar dot draw", arguments: ThemeID.allCases)
    func pieces(theme: ThemeID) async throws {
        let harness = try await TrackerHarness()
        let picker = TagPicker(controls: harness.controls).chronoTheme(.theme(for: theme))
        #expect(Offscreen.draw(picker).width > 0)
        for _ in 0..<3 {
            let dot = RecordingDot(model: harness.controls).chronoTheme(.theme(for: theme))
            #expect(Offscreen.draw(dot).width > 0)
            if harness.controls.state == .idle {
                await harness.controls.start()
            } else {
                await harness.controls.toggle()
            }
        }
    }
}
