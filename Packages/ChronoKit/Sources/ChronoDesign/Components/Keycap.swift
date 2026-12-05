import SwiftUI

/// A keyboard shortcut hint such as `⌘1` or `⌥Space`. VoiceOver reads the keys as words.
public struct Keycap: View {
    @Environment(\.chronoTheme) private var theme
    /// The keys as shown, modifiers first.
    public let keys: String

    public init(_ keys: String) {
        self.keys = keys
    }

    private static let modifierNames: [Character: String] = [
        "⌃": "Control", "⌥": "Option", "⇧": "Shift", "⌘": "Command",
    ]

    private static let keyNames: [String: String] = [
        "⏎": "Return", "↩": "Return", "⎋": "Escape", "⌫": "Delete", "⇥": "Tab", ",": "Comma", ".": "Period",
        "←": "Left Arrow", "→": "Right Arrow", "↑": "Up Arrow", "↓": "Down Arrow",
    ]

    /// The keys spelled out, such as "Command 1" or "Option Space".
    public var accessibilityText: String {
        let modifiers = keys.prefix { Self.modifierNames[$0] != nil }
        let key = String(keys.dropFirst(modifiers.count))
        let words = modifiers.compactMap { Self.modifierNames[$0] } + (key.isEmpty ? [] : [Self.keyNames[key] ?? key])
        return words.joined(separator: " ")
    }

    public var body: some View {
        Text(keys)
            .chronoFont(.label)
            .foregroundStyle(theme.colors.textSecondary)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xxs)
            .background(theme.colors.surfaceHigh, in: RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                    .strokeBorder(theme.colors.borderSubtle, lineWidth: 1)
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
    }
}

#Preview("Keycap") {
    ThemePreviews {
        HStack(spacing: Spacing.md) {
            Keycap("⌘1")
            Keycap("⌥Space")
            Keycap("⌘⏎")
            Keycap("Space")
        }
    }
}
