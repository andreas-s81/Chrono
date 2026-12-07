import ChronoCore
import ChronoDesign
import SwiftUI

/// "System & Shortcuts" on Settings' General tab (spec menu-bar D3, D18): Launch at Login, the shortcut, and a line on
/// Shortcuts, Spotlight and links (spec automation D13). Everything applies at once.
public struct SystemShortcutsCard: View {
    @Environment(\.chronoTheme) private var theme
    private let model: QuickStartViewModel
    private let loginItem: LoginItemViewModel

    private static let symbol = "keyboard"

    public init(model: QuickStartViewModel, loginItem: LoginItemViewModel) {
        self.model = model
        self.loginItem = loginItem
    }

    public var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                CardHeader(symbol: Self.symbol, title: MenuBarStrings.cardTitle, subtitle: MenuBarStrings.cardSubtitle)
                LaunchAtLoginRow(model: loginItem)
                CardDivider()
                SettingRow(title: MenuBarStrings.shortcutTitle, detail: MenuBarStrings.shortcutCaption) {
                    Picker(MenuBarStrings.shortcutPicker, selection: selection) {
                        ForEach(HotKeyChoice.allCases, id: \.self) { choice in
                            Text(MenuBarStrings.keycap(choice) ?? MenuBarStrings.shortcutOff).tag(choice)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityIdentifier(MenuBarAccessibilityID.shortcutPicker)
                }
                CardDivider()
                Text(MenuBarStrings.automationNote)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let failure = model.failure {
                    Text(failure)
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.statusDanger)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var selection: Binding<HotKeyChoice> {
        Binding(get: { model.choice }, set: { choice in Task { await model.choose(choice) } })
    }
}

/// The Launch at Login switch, what the system wants first, and a failure (D18). It reads the system again when it
/// appears and whenever Chrono becomes active.
private struct LaunchAtLoginRow: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    let model: LoginItemViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            SettingRow(title: MenuBarStrings.launchAtLogin, detail: MenuBarStrings.launchAtLoginDetail) {
                Toggle(MenuBarStrings.launchAtLogin, isOn: isOn)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(!model.isAvailable)
                    .accessibilityIdentifier(MenuBarAccessibilityID.launchAtLogin)
            }
            if model.needsApproval {
                HStack(spacing: Spacing.md) {
                    note(MenuBarStrings.loginItemApproval, theme.colors.textSecondary)
                    Spacer(minLength: Spacing.md)
                    Button(MenuBarStrings.openSystemSettings) { model.openSystemSettings() }
                        .buttonStyle(ChronoButtonStyle(.secondary))
                }
            }
            if !model.isAvailable { note(MenuBarStrings.loginItemUnavailable, theme.colors.textSecondary) }
            if let failure = model.failure { note(failure, theme.colors.statusDanger) }
        }
        .onAppear { model.refresh() }
        .onChange(of: scenePhase) { if scenePhase == .active { model.refresh() } }
    }

    private var isOn: Binding<Bool> {
        Binding(get: { model.isOn }, set: { model.setEnabled($0) })
    }

    private func note(_ text: String, _ color: Color) -> some View {
        Text(text)
            .chronoFont(.caption)
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The toolbar's "⌥Space quick start" (D15): nothing when the shortcut is off.
public struct QuickStartHint: View {
    private enum Layout {
        static let dot: CGFloat = 8
    }

    @Environment(\.chronoTheme) private var theme
    private let model: QuickStartViewModel
    private let controls: TimerControlsViewModel

    public init(model: QuickStartViewModel, controls: TimerControlsViewModel) {
        self.model = model
        self.controls = controls
    }

    public var body: some View {
        if let keycap = model.keycap {
            HStack(spacing: Spacing.md) {
                Circle()
                    .fill(controls.state == .running ? theme.colors.accentPrimary : theme.colors.textMuted)
                    .frame(width: Layout.dot, height: Layout.dot)
                    .accessibilityHidden(true)
                ShortcutHint(keys: keycap, label: MenuBarStrings.quickStart, labelColor: theme.colors.textSecondary)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.xs)
            // An opaque backdrop: the toolbar's glass shows whatever is behind it, and the contrast audit measures
            // those pixels.
            .background(theme.colors.surfaceContainer, in: Capsule())
            // The toolbar would otherwise shorten the keycap to "⌥SPA…" in a narrow window.
            .fixedSize()
        }
    }
}
