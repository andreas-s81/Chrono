import ChronoCore
import ChronoDesign
import SwiftUI

/// "Quick Start & Automation" on Settings' General tab (spec menu-bar D3): the shortcut, and a line on Shortcuts,
/// Spotlight and links (spec automation D13). It applies at once, apart from the screen's Save.
public struct QuickStartCard: View {
    @Environment(\.chronoTheme) private var theme
    private let model: QuickStartViewModel

    private static let symbol = "keyboard"

    public init(model: QuickStartViewModel) {
        self.model = model
    }

    public var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                CardHeader(symbol: Self.symbol, title: MenuBarStrings.cardTitle, subtitle: MenuBarStrings.cardSubtitle)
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
