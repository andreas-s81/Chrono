import ChronoDesign
import SwiftUI

/// Hooks the tracker's actions into the shell's menus (spec tracker "Wiring"), and keeps their titles and enabled
/// state in step with the timer.
@MainActor
public enum TrackerCommands {
    public static func register(on shell: RootViewModel, screen: TrackerViewModel) {
        let controls = screen.controls
        shell.register(
            ShellActionHandler(isEnabled: true) { [weak shell] in
                // Switching screens would close an editor open elsewhere.
                guard !screen.otherEditorIsOpen() else { return }
                shell?.select(.tracker)
                screen.presentNewEntry()
            }, for: .newEntry)
        shell.register(
            ShellActionHandler(isEnabled: true) { [weak shell] in
                guard !screen.otherEditorIsOpen() else { return }
                shell?.select(.tracker)
                screen.presentTagPicker()
            }, for: .focusTagInput)
        registerTimer(on: shell, screen: screen, state: controls.state)
        controls.onStateChange = { [weak shell, weak screen] state in
            guard let shell, let screen else { return }
            registerTimer(on: shell, screen: screen, state: state)
        }
    }

    private static func registerTimer(on shell: RootViewModel, screen: TrackerViewModel, state: TimerState) {
        let controls = screen.controls
        let title =
            switch state {
            case .idle: ShellStrings.startTimer
            case .running: TrackerStrings.pauseTimer
            case .paused: TrackerStrings.resumeTimer
            }
        shell.register(
            ShellActionHandler(title: title, isEnabled: true) { Task { await controls.toggle() } }, for: .toggleTimer)
        shell.register(
            ShellActionHandler(isEnabled: state != .idle) {
                // The lunch question can't show over the editor sheet, which is modal.
                guard !screen.isEditorOpen else { return }
                Task { await controls.requestLog() }
            }, for: .commitTimer)
    }
}

/// The dot on Timer in the sidebar: accent while running, muted while paused, the clock symbol when idle (D18).
public struct RecordingDot: View {
    private enum Layout {
        static let dot: CGFloat = 8
        static let width: CGFloat = 16
    }

    @Environment(\.chronoTheme) private var theme
    private let model: TimerControlsViewModel

    public init(model: TimerControlsViewModel) {
        self.model = model
    }

    public var body: some View {
        Group {
            switch model.state {
            case .idle: Image(systemName: ShellRoute.tracker.symbol)
            case .running: dot(theme.colors.accentPrimary)
            case .paused: dot(theme.colors.textMuted)
            }
        }
        .frame(width: Layout.width)
    }

    private func dot(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: Layout.dot, height: Layout.dot)
    }
}
