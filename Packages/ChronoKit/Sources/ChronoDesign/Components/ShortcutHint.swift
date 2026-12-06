import SwiftUI

/// A keycap with what it does, such as "Space  Toggle timer" in the tracker's hint bar or "⌥Space  quick start" in
/// the toolbar (spec revision 2). VoiceOver reads the action first, then the keys: "Toggle timer, Space".
public struct ShortcutHint: View {
    @Environment(\.chronoTheme) private var theme
    /// The keys, as a `Keycap` shows them.
    public let keys: String
    /// What the keys do.
    public let label: String
    /// The label's colour; `textMuted` unless a lighter backdrop (the toolbar's) needs more contrast.
    private let labelColor: Color?

    public init(keys: String, label: String, labelColor: Color? = nil) {
        self.keys = keys
        self.label = label
        self.labelColor = labelColor
    }

    /// What VoiceOver reads.
    public var accessibilityText: String {
        [label, Keycap(keys).accessibilityText].joined(separator: ", ")
    }

    public var body: some View {
        // Only the label is an element, and it speaks the keys too: an element that spanned the keycap as well would
        // cover two backdrops, which the contrast audit cannot judge.
        HStack(spacing: Spacing.sm) {
            Keycap(keys)
                .accessibilityHidden(true)
            Text(label)
                .chronoFont(.caption)
                .foregroundStyle(labelColor ?? theme.colors.textMuted)
                .accessibilityLabel(accessibilityText)
        }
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
