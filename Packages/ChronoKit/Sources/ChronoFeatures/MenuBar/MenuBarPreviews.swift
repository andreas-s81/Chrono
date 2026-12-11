import ChronoCore
import ChronoDesign
import SwiftUI

/// The menu-bar views in both themes (NFR AR10), over fakes.
extension QuickStartViewModel {
    static func preview(_ stores: Stores = InMemoryStores().stores) -> QuickStartViewModel {
        QuickStartViewModel(settings: stores.settings, registrar: FakeHotKeyRegistrar()) {}
    }
}

private struct PanelPreview: View {
    @State private var controls: TimerControlsViewModel
    @State private var workTarget: WorkTargetViewModel
    @State private var shortcut: QuickStartViewModel
    @State private var shell: RootViewModel

    init() {
        let stores = InMemoryStores().stores
        let time = FixedTimeSource(.distantPast)
        let calendar = Calendar.autoupdatingCurrent
        let timer = TimerService(activeSession: stores.activeSession, time: time)
        _controls = State(
            initialValue: TimerControlsViewModel(stores: stores, timer: timer, time: time, calendar: calendar))
        _workTarget = State(
            initialValue: WorkTargetViewModel(
                stores: stores, targets: DailyTargetService(stores: stores, calendar: calendar),
                days: ManualDayChangeSource(), time: time, calendar: calendar))
        _shortcut = State(initialValue: .preview(stores))
        _shell = State(initialValue: RootViewModel(settings: stores.settings, defaults: .standard))
    }

    var body: some View {
        MenuBarPanel(controls: controls, workTarget: workTarget, shortcut: shortcut, shell: shell) {}
    }
}

#Preview("Panel") {
    PanelPreview()
}

#Preview("Shortcut card") {
    @Previewable @State var model = QuickStartViewModel.preview()
    ThemePreviews {
        SystemShortcutsCard(model: model, loginItem: LoginItemViewModel(item: FakeLoginItem()))
    }
    .frame(width: 800, height: 220)
}
