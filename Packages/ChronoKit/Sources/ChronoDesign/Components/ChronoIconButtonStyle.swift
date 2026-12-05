import SwiftUI

/// A round, icon-only button: the sidebar's `+`, a row's edit and more buttons, the popover's trash, open-window
/// and settings buttons (spec revision 2). Use it with a titled button, such as
/// `Button("New Tag", systemImage: "plus") {}`: the style shows only the icon, and the title stays the
/// accessibility label.
public struct ChronoIconButtonStyle: ButtonStyle {
    public enum Size: Sendable, CaseIterable {
        /// Toolbars and popovers.
        case regular
        /// Inside rows and section headers.
        case compact

        /// The circle's diameter.
        public var diameter: CGFloat {
            switch self {
            case .regular: 32
            case .compact: 24
            }
        }

        /// The symbol's point size.
        public var iconSize: CGFloat {
            switch self {
            case .regular: 14
            case .compact: 12
            }
        }
    }

    public let size: Size

    public init(size: Size = .regular) {
        self.size = size
    }

    /// The symbol's token: brighter while hovered or pressed.
    public static func foregroundToken(isActive: Bool) -> KeyPath<ColorValues, RGBA> {
        isActive ? \.textPrimary : \.textSecondary
    }

    public func makeBody(configuration: Configuration) -> some View {
        ChronoIconButton(configuration: configuration, size: size)
    }
}

extension ButtonStyle where Self == ChronoIconButtonStyle {
    /// `.buttonStyle(.chronoIcon())` or `.chronoIcon(size: .compact)`.
    public static func chronoIcon(size: ChronoIconButtonStyle.Size = .regular) -> ChronoIconButtonStyle {
        ChronoIconButtonStyle(size: size)
    }
}

private struct ChronoIconButton: View {
    let configuration: ButtonStyleConfiguration
    let size: ChronoIconButtonStyle.Size

    @Environment(\.chronoTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        let isActive = isEnabled && (isHovered || configuration.isPressed)
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: size.iconSize, weight: .medium))
            .foregroundStyle(theme.colors[dynamicMember: ChronoIconButtonStyle.foregroundToken(isActive: isActive)])
            .frame(width: size.diameter, height: size.diameter)
            .background {
                if isActive {
                    Circle().fill(theme.colors.surfaceHigh)
                }
            }
            .opacity(isEnabled ? 1 : Opacity.disabled)
            .contentShape(Circle())
            .onHover { hovering in
                withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) { isHovered = hovering }
            }
    }
}

#Preview("ChronoIconButtonStyle") {
    ThemePreviews {
        GalleryDemos.iconButtons
    }
}
