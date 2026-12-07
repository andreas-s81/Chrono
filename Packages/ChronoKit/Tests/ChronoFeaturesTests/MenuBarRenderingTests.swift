import AppKit
import ChronoCore
import ChronoDesign
import SwiftUI
import Testing

@testable import ChronoFeatures

/// Draws the menu-bar views off-screen in both themes, and checks what closing the panel does.
@MainActor
@Suite("MenuBar rendering", .serialized, .timeLimit(.minutes(1)))
struct MenuBarRenderingTests {
    /// Drawing holds the main actor for seconds, so waits here are generous.
    private static let patience = Duration.seconds(30)

    @MainActor
    private struct Rig {
        let timer: TimerControlsHarness
        let days = ManualDayChangeSource()
        let workTarget: WorkTargetViewModel
        let registrar: FakeHotKeyRegistrar
        let shortcut: QuickStartViewModel
        let shell: RootViewModel
        let defaults: ScratchDefaults

        var controls: TimerControlsViewModel { timer.model }

        init() async throws {
            timer = try await TimerControlsHarness()
            registrar = FakeHotKeyRegistrar()
            defaults = try ScratchDefaults()
            workTarget = WorkTargetViewModel(
                stores: timer.stores,
                targets: DailyTargetService(stores: timer.stores, calendar: scheduleCalendar), days: days,
                time: timer.time, calendar: scheduleCalendar)
            shortcut = QuickStartViewModel(settings: timer.stores.settings, registrar: registrar) {}
            shell = RootViewModel(settings: timer.stores.settings, defaults: defaults.defaults)
        }

        func panel() -> MenuBarPanel {
            MenuBarPanel(controls: controls, workTarget: workTarget, shortcut: shortcut, shell: shell) {}
        }
    }

    private func draw(_ view: some View, named name: String, theme: ThemeID) throws {
        let size = Offscreen.draw(view)
        #expect(size.width > 0 && size.height > 0)
        try Offscreen.writeGalleryPNG(view, named: "menubar-\(name)-\(theme.rawValue)", size: size)
    }

    @Test("Idle, running, paused, each question and a failure", arguments: ThemeID.allCases)
    func panel(theme: ThemeID) async throws {
        let rig = try await Rig()
        await rig.shell.choose(theme.appearance)
        let controls = rig.controls
        try draw(rig.panel(), named: "idle", theme: theme)

        controls.setTitle("Refactoring the telemetry pipeline")
        await controls.start()
        rig.timer.time.now = december(7, 14)
        try draw(rig.panel(), named: "running", theme: theme)
        await controls.requestLog()
        try draw(rig.panel(), named: "lunch", theme: theme)
        controls.requestDiscard()
        try draw(rig.panel(), named: "discard", theme: theme)
        controls.question = nil
        controls.failure = "The timer didn't change."
        await controls.toggle()
        try draw(rig.panel(), named: "paused", theme: theme)
    }

    @Test("The card, with a refused shortcut, and the hint; no hint when off", arguments: ThemeID.allCases)
    func settings(theme: ThemeID) async throws {
        let rig = try await Rig()
        rig.registrar.succeeds = false
        await rig.shortcut.load()
        let chronoTheme = ChronoTheme.theme(for: theme)
        let loginItem = LoginItemViewModel(item: FakeLoginItem(status: .requiresApproval))
        let card = SystemShortcutsCard(model: rig.shortcut, loginItem: loginItem).chronoTheme(chronoTheme)
            .frame(width: 340)
        try draw(card, named: "card", theme: theme)
        let hint = QuickStartHint(model: rig.shortcut, controls: rig.controls).chronoTheme(chronoTheme)
        try draw(hint, named: "hint", theme: theme)

        await rig.shortcut.choose(.off)
        #expect(rig.shortcut.keycap == nil)
        #expect(Offscreen.draw(QuickStartHint(model: rig.shortcut, controls: rig.controls)) == .zero)
    }

    @Test("Closing answers the question safely, forgets the failure and saves the title (D7, D14)")
    func closing() async throws {
        let rig = try await Rig()
        let controls = rig.controls
        await controls.start()
        rig.timer.time.now = december(7, 14)
        await controls.requestLog()
        controls.setTitle("Typed before closing")
        controls.failure = "old"

        await controls.panelClosed()

        #expect(controls.question == nil)
        #expect(controls.failure == nil)
        #expect(try await rig.timer.session?.title == "Typed before closing")
        #expect(try await rig.timer.entries.isEmpty)
    }

    @Test("An idle title survives closing (D6)")
    func idleDraft() async throws {
        let rig = try await Rig()
        rig.controls.setTitle("Later")

        await rig.controls.panelClosed()

        #expect(rig.controls.title == "Later")
    }

    @Test("Releasing the panel's content stops its following, so nothing runs while closed (D14)")
    func released() async throws {
        let rig = try await Rig()
        let window = NSWindow(contentViewController: NSHostingController(rootView: rig.panel()))
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.orderBack(nil)
        await eventually(within: Self.patience) { rig.days.subscriberCount == 1 }

        window.orderOut(nil)
        window.contentViewController = nil

        await eventually(within: Self.patience) { rig.days.subscriberCount == 0 }
    }
}
