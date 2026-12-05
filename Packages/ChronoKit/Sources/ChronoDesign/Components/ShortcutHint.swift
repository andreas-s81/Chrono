import SwiftUI

/// A keycap with what it does, such as "Space  Toggle timer" in the tracker's hint bar or "⌥Space  quick start" in
/// the toolbar (spec revision 2). VoiceOver reads the action first, then the keys: "Toggle timer, Space".
public struct ShortcutHint: View {
    @Environment(\.chronoTheme) private var theme
    /// The keys, as a `Keycap` shows them.
    public let keys: String
    /// What the keys do.
    public let label: String

    public init(keys: String, label: String) {
        self.keys = keys
        self.label = label
    }

    /// What VoiceOver reads.
    public var accessibilityText: String {
        [label, Keycap(keys).accessibilityText].joined(separator: ", ")
    }

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            Keycap(keys)
            Text(label)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textMuted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isStaticText)
    }
}

#Preview("ShortcutHint") {
    ThemePreviews {
        HStack(spacing: Spacing.xl) {
            ShortcutHint(keys: "Space", label: "Toggle timer")
            ShortcutHint(keys: "⌘⏎", label: "Log session")
            ShortcutHint(keys: "⌥Space", label: "quick start")
        }
    }
}
