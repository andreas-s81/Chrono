import SwiftUI

/// The surface of a timeline block: the tag's colour as a tint, like a tag pill, with all text in `textPrimary`.
/// Tag colours are any colour the user picks, and only the primary text stays readable on every one of them, so the
/// fill never gets stronger than a pill's: selection and the running block change the border (NFR QA6).
public struct BlockSurface: ViewModifier {
    public enum Emphasis: Sendable, CaseIterable {
        case regular
        /// Set aside by the legend filter. The text stays as it is.
        case dimmed
        /// Selected, or running: an outline in the accent.
        case outlined

        public var fillOpacity: Double {
            switch self {
            case .regular, .outlined: Opacity.tintFill
            case .dimmed: Opacity.blockDimmed
            }
        }

        var borderWidth: CGFloat {
            self == .outlined ? 2 : 1
        }
    }

    /// The colour of a block: its tag's, or a neutral one without a tag.
    public static func color(tagHex: String?, in theme: ChronoTheme) -> RGBA {
        tagHex.map { TagColor.resolve($0, in: theme) } ?? theme.colors.rgba.textMuted
    }

    /// The text colour of everything on a block.
    public nonisolated static var textToken: KeyPath<ColorValues, RGBA> { \.textPrimary }

    @Environment(\.chronoTheme) private var theme
    private let color: RGBA
    private let emphasis: Emphasis

    public init(color: RGBA, emphasis: Emphasis) {
        self.color = color
        self.emphasis = emphasis
    }

    public func body(content: Content) -> some View {
        let tint = Color(color)
        let shape = RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
        let border = emphasis == .outlined ? theme.colors.accentPrimary : tint.opacity(Opacity.tintBorder)
        content
            .foregroundStyle(Color(theme.colors.rgba[keyPath: Self.textToken]))
            .background(tint.opacity(emphasis.fillOpacity), in: shape)
            .overlay(shape.strokeBorder(border, lineWidth: emphasis.borderWidth))
    }
}
