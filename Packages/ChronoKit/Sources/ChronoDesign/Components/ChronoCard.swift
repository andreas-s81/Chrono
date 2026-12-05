import SwiftUI

/// A flat card: `surfaceContainer` fill with a 1 pt `borderSubtle` border, separated by colour, not shadow.
/// Content without its own colour is drawn in `textPrimary`.
public struct ChronoCard<Content: View>: View {
    public enum Style: Sendable {
        /// KPI cards, lists. Radius 12.
        case standard
        /// The hero timer card. Radius 16, more padding.
        case hero

        public var radius: CGFloat {
            switch self {
            case .standard: Radius.xl
            case .hero: Radius.xxl
            }
        }

        public var padding: CGFloat {
            switch self {
            case .standard: Spacing.xl
            case .hero: Spacing.xxxl
            }
        }
    }

    @Environment(\.chronoTheme) private var theme
    private let style: Style
    private let content: Content

    public init(style: Style = .standard, @ViewBuilder content: () -> Content) {
        self.style = style
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.radius, style: .continuous)
        content
            .foregroundStyle(theme.colors.textPrimary)
            .padding(style.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.colors.surfaceContainer, in: shape)
            .overlay(shape.strokeBorder(theme.colors.borderSubtle, lineWidth: 1))
            .accessibilityElement(children: .contain)
    }
}

#Preview("ChronoCard") {
    ThemePreviews {
        ChronoCard { Text("Standard card").chronoFont(.body) }
        ChronoCard(style: .hero) { Text("Hero card").chronoFont(.sectionHeader) }
    }
}
