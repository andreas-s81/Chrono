import AppKit
import ChronoCore
import ChronoFeatures
import ChronoSystem
import SwiftUI

/// The menu-bar module (spec menu-bar "Wiring"). The view models exist from the start, for the scenes; the status
/// item is created once the app has finished launching.
@MainActor
final class MenuBarModule {
    /// The Settings card and the toolbar hint read it.
    let shortcut: QuickStartViewModel
    /// Launch at Login on the Settings card (spec menu-bar D18).
    let loginItem: LoginItemViewModel
    /// Handed to the app's commands, so the panel can bring up the main window.
    let opener = MainWindowOpener()

    /// The panel's own timer view model (D6).
    private let controls: TimerControlsViewModel
    private let workTarget: WorkTargetViewModel
    private let label: StatusLabelViewModel
    private let shell: RootViewModel
    private let calendar: Calendar
    private let toggle = PanelToggle()
    private let opensPanelAtLaunch: Bool
    private var item: StatusItemController?
    private var following: [Task<Void, Never>] = []

    init(dependencies: MenuBarSources, usesFakes: Bool, opensPanelAtLaunch: Bool) {
        self.opensPanelAtLaunch = opensPanelAtLaunch
        let stores = dependencies.stores
        let time = dependencies.time
        shell = dependencies.shell
        calendar = dependencies.calendar
        controls = TimerControlsViewModel(
            stores: stores, timer: dependencies.timer, time: time, calendar: dependencies.calendar)
        workTarget = WorkTargetViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: calendar), days: dependencies.days,
            time: time, calendar: dependencies.calendar)
        label = StatusLabelViewModel(stores: stores, time: time)
        // An in-memory launch (UI tests) registers nothing, so a test never takes ⌥Space from you (D16).
        let registrar: any HotKeyRegistrar = usesFakes ? FakeHotKeyRegistrar() : CarbonHotKeyRegistrar()
        shortcut = QuickStartViewModel(settings: stores.settings, registrar: registrar) { [toggle] in
            toggle.perform()
        }
        // In memory a fake, so a test never adds Chrono to your Login Items.
        loginItem = LoginItemViewModel(item: usesFakes ? FakeLoginItem() : SystemLoginItem())
    }

    /// Creates the status item, registers the shortcut and starts following the timer.
    func install() {
        let item = StatusItemController(
            identifier: MenuBarAccessibilityID.statusItem, panelTitle: MenuBarPanel.windowTitle,
            makeContent: { [unowned self] in makeContent() },
            didClose: { [controls] in Task { await controls.panelClosed() } })
        self.item = item
        toggle.perform = { [weak item] in item?.toggle() }
        label.onChange = { [weak item] label in
            item?.show(symbol: label.symbol, title: label.title, accessibility: label.accessibility)
        }
        following = [
            Task { await controls.run() },
            Task { await label.run() },
            Task { await shortcut.load() },
        ]
        // For UI tests, which cannot click the status item (the configuration only allows it in memory).
        if opensPanelAtLaunch { toggle.perform() }
    }

    /// Opens the panel on the question about logging the session, ending at `end` or now: how a Stop from outside
    /// asks about lunch (spec automation D7). The panel does not activate Chrono (D17).
    func askToLog(endingAt end: Date?) async {
        if item?.isOpen != true { item?.open() }
        await controls.requestLog(endingAt: end)
    }

    private func makeContent() -> NSViewController {
        let panel = MenuBarPanel(controls: controls, workTarget: workTarget, shortcut: shortcut, shell: shell) {
            [weak self] in
            self?.showMainWindow()
        }
        let hosting = NSHostingController(rootView: panel.environment(\.calendar, calendar))
        hosting.sizingOptions = [.preferredContentSize]
        return hosting
    }

    private func showMainWindow() {
        item?.close()
        NSApp.activate()
        opener.open()
    }
}

/// What the shortcut does, filled in once the status item exists.
@MainActor
private final class PanelToggle {
    var perform: () -> Void = {}
}

/// What the menu-bar module needs from the app.
struct MenuBarSources {
    let stores: Stores
    let timer: TimerService
    let time: any TimeSource
    let days: any DayChangeSource
    let calendar: Calendar
    let shell: RootViewModel
}
