import SwiftUI

/// A tag chip: `#name` in mono, in the tag's colour on a 20% tint of it.
public struct TagPill: View {
    public enum Size: Sendable {
        /// Headers and the tracker's tag field. Radius 6.
        case regular
        /// Dense rows. Radius 4, tighter padding.
        case compact

        public var horizontalPadding: CGFloat {
            switch self {
            case .regular: Spacing.md
            case .compact: Spacing.sm
            }
        }

        public var verticalPadding: CGFloat {
            switch self {
            case .regular: Spacing.xxs
            case .compact: 1
            }
        }

        public var radius: CGFloat {
            switch self {
            case .regular: Radius.md
            case .compact: Radius.sm
            }
        }
    }

    @Environment(\.chronoTheme) private var theme
    private let name: String
    private let colorHex: String?
    private let size: Size

    public init(name: String, colorHex: String?, size: Size = .regular) {
        self.name = name.hasPrefix("#") ? String(name.dropFirst()) : name
        self.colorHex = colorHex
        self.size = size
    }

    /// The visible text: the name with one leading `#`.
    public var displayText: String { Self.label(name) }

    /// How a tag's name is written everywhere: `#name`. A convention of the design, not a sentence, so not localized.
    public static func label(_ name: String) -> String { "#\(name)" }

    /// What VoiceOver reads, so the colour is never the only signal.
    public var accessibilityText: String { DesignStrings.tag(name) }

    /// The tag colour, or the theme's `accentTertiary` when it is missing or invalid.
    public func resolvedColor(in theme: ChronoTheme) -> RGBA {
        TagColor.resolve(colorHex, in: theme)
    }

    public var body: some View {
        let color = Color(resolvedColor(in: theme))
        Text(displayText)
            .chronoFont(.monoCaption)
            .foregroundStyle(color)
            .lineLimit(1)
            .padding(.horizontal, size.horizontalPadding)
            .padding(.vertical, size.verticalPadding)
            .background(color.tintFill, in: RoundedRectangle(cornerRadius: size.radius, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(.isStaticText)
    }
}

#Preview("TagPill") {
    ThemePreviews {
        HStack(spacing: Spacing.md) {
            TagPill(name: "deepwork", colorHex: "#ff6b35")
            TagPill(name: "interface", colorHex: "#4ea8de")
            TagPill(name: "engineering", colorHex: "#f9a03f", size: .compact)
            TagPill(name: "fallback", colorHex: "#zzzzzz", size: .compact)
        }
    }
}
