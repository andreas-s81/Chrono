import SwiftUI

/// A small filled circle in a tag's colour. Decorative: the tag's name always appears next to it, so
/// VoiceOver skips it.
public struct ColorDot: View {
    @Environment(\.chronoTheme) private var theme
    private let colorHex: String?
    public let diameter: CGFloat

    public init(colorHex: String?, diameter: CGFloat = 8) {
        self.colorHex = colorHex
        self.diameter = diameter
    }

    /// The tag colour, or the theme's `accentTertiary` when it is missing or invalid.
    public func resolvedColor(in theme: ChronoTheme) -> RGBA {
        TagColor.resolve(colorHex, in: theme)
    }

    public var body: some View {
        Circle()
            .fill(Color(resolvedColor(in: theme)))
            .frame(width: diameter, height: diameter)
            .accessibilityHidden(true)
    }
}

/// Tag colours are user data: parse them, and fall back to a theme colour instead of failing.
enum TagColor {
    static func resolve(_ hex: String?, in theme: ChronoTheme) -> RGBA {
        hex.flatMap(RGBA.init(hex:)) ?? theme.colors.rgba.accentTertiary
    }
}

#Preview("ColorDot") {
    ThemePreviews {
        HStack(spacing: Spacing.md) {
            ForEach(TagPalette.presets, id: \.self) { ColorDot(colorHex: $0) }
            ColorDot(colorHex: "not a colour", diameter: 12)
        }
    }
}
