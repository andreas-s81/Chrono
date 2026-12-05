import SwiftUI

/// A keyboard shortcut hint such as `⌘1` or `⌥Space`, drawn as a low-profile key: a recessed `surfaceBase` cap with
/// a subtle border and a highlight along its top edge (spec revision 2, "Adopted" 4). VoiceOver reads the keys as
/// words.
public struct Keycap: View {
    /// The cap's fill.
    public static let fillToken: KeyPath<ColorValues, RGBA> = \.surfaceBase
    /// The top-edge highlight's colour, drawn at `Opacity.keycapHighlight`.
    public static let highlightToken: KeyPath<ColorValues, RGBA> = \.textPrimary
    /// The highlight's thickness.
    public static let highlightHeight: CGFloat = 1

    @Environment(\.chronoTheme) private var theme
    /// The keys as shown, modifiers first.
    public let keys: String

    public init(_ keys: String) {
        self.keys = keys
    }

    /// The modifier symbols, in the order macOS shows them.
    private static let modifiers: Set<Character> = ["⌃", "⌥", "⇧", "⌘"]

    /// The keys spelled out, such as "Command 1" or "Option Space".
    public var accessibilityText: String {
        let modifiers = keys.prefix { Self.modifiers.contains($0) }
        let key = String(keys.dropFirst(modifiers.count))
        let words =
            modifiers.compactMap { DesignStrings.keyName(String($0)) }
            + (key.isEmpty ? [] : [DesignStrings.keyName(key) ?? key])
        return words.joined(separator: " ")
    }

    public var body: some View {
        let cap = RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
        Text(keys)
            .chronoFont(.label)
            .foregroundStyle(theme.colors.textSecondary)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xxs)
            .background(theme.colors[dynamicMember: Self.fillToken], in: cap)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(theme.colors[dynamicMember: Self.highlightToken].opacity(Opacity.keycapHighlight))
                    .frame(height: Self.highlightHeight)
                    .padding(.horizontal, Radius.sm)
            }
            .overlay(cap.strokeBorder(theme.colors.borderSubtle, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(.isStaticText)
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
