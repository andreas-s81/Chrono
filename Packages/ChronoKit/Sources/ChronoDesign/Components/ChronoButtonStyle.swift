import SwiftUI

/// Chrono's button look: `.buttonStyle(.chrono(.primary, glowing: isRecording))`.
///
/// Primary and secondary buttons are pills, as in every per-screen design (spec revision 2, "Adopted" 2);
/// destructive buttons and dense rows use the rounded shape.
///
/// Hover brightens the fill, pressing shrinks the button slightly, and a disabled button fades. A glowing
/// button pulses its accent shadow; with Reduce Motion on, the glow stays static.
public struct ChronoButtonStyle: ButtonStyle {
    public enum Variant: Sendable, CaseIterable {
        /// `accentPrimary` fill with `onAccent` text: the one main action on a screen.
        case primary
        /// `surfaceHigh` fill with a subtle border.
        case secondary
        /// `statusDanger` fill, for deleting or discarding.
        case destructive
    }

    /// The outline of the button.
    public enum Shape: Sendable, CaseIterable {
        /// Full radius: the timer controls and the main actions.
        case pill
        /// `Radius.lg`: dense rows, sheets and destructive actions.
        case rounded

        /// The corner radius this shape resolves to.
        public var cornerRadius: CGFloat {
            switch self {
            case .pill: Radius.full
            case .rounded: Radius.lg
            }
        }
    }

    /// How a pressed or hovered button reacts.
    enum Feedback {
        /// Brightness added while hovered, and removed while pressed.
        static let brightness = 0.06
        /// The scale while pressed.
        static let pressedScale = 0.97
    }

    /// The exact colours a variant draws with.
    public struct Colors: Sendable, Equatable {
        public let fill: RGBA
        public let text: RGBA
        public let border: RGBA?

        public init(fill: RGBA, text: RGBA, border: RGBA?) {
            self.fill = fill
            self.text = text
            self.border = border
        }
    }

    public let variant: Variant
    public let glowing: Bool
    public let shape: Shape

    /// - Parameter shape: defaults to `defaultShape(for:)`.
    public init(_ variant: Variant, glowing: Bool = false, shape: Shape? = nil) {
        self.variant = variant
        self.glowing = glowing
        self.shape = shape ?? Self.defaultShape(for: variant)
    }

    /// Pills for primary and secondary buttons, rounded for destructive ones.
    public static func defaultShape(for variant: Variant) -> Shape {
        switch variant {
        case .primary, .secondary: .pill
        case .destructive: .rounded
        }
    }

    public static func resolvedColors(for variant: Variant, theme: ChronoTheme) -> Colors {
        let tokens = theme.colors.rgba
        return switch variant {
        case .primary: Colors(fill: tokens.accentPrimary, text: tokens.onAccent, border: nil)
        case .secondary: Colors(fill: tokens.surfaceHigh, text: tokens.textPrimary, border: tokens.borderSubtle)
        case .destructive: Colors(fill: tokens.statusDanger, text: tokens.onAccent, border: nil)
        }
    }

    /// The glow's pulse, or `nil` when the button doesn't glow or Reduce Motion is on.
    public static func glowAnimation(glowing: Bool, reduceMotion: Bool) -> Animation? {
        glowing ? Motion.animation(Motion.pulseGlow, reduceMotion: reduceMotion) : nil
    }

    public func makeBody(configuration: Configuration) -> some View {
        ChronoButton(configuration: configuration, variant: variant, glowing: glowing, shape: shape)
    }
}

extension ButtonStyle where Self == ChronoButtonStyle {
    /// `.buttonStyle(.chrono(.primary, glowing: true))`, or `.chrono(.secondary, shape: .rounded)`.
    public static func chrono(
        _ variant: ChronoButtonStyle.Variant, glowing: Bool = false, shape: ChronoButtonStyle.Shape? = nil
    ) -> ChronoButtonStyle {
        ChronoButtonStyle(variant, glowing: glowing, shape: shape)
    }
}

private struct ChronoButton: View {
    let configuration: ButtonStyleConfiguration
    let variant: ChronoButtonStyle.Variant
    let glowing: Bool
    let shape: ChronoButtonStyle.Shape

    @Environment(\.chronoTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false
    @State private var isGlowPeak = false

    var body: some View {
        let colors = ChronoButtonStyle.resolvedColors(for: variant, theme: theme)
        let glowAnimation = ChronoButtonStyle.glowAnimation(glowing: glowing, reduceMotion: reduceMotion)
        let outline = RoundedRectangle(cornerRadius: shape.cornerRadius, style: .continuous)
        let feedback = ChronoButtonStyle.Feedback.self
        configuration.label
            .chronoFont(.bodyEmphasis)
            .foregroundStyle(Color(colors.text))
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.md)
            .background(Color(colors.fill), in: outline)
            .overlay {
                if let border = colors.border { outline.strokeBorder(Color(border), lineWidth: 1) }
            }
            .brightness(
                configuration.isPressed ? -feedback.brightness : isHovered && isEnabled ? feedback.brightness : 0
            )
            .scaleEffect(configuration.isPressed ? feedback.pressedScale : 1)
            .chronoShadow(glowing ? Elevation.glow(theme: theme, intensity: isGlowPeak ? 1 : 0) : Elevation.none)
            .animation(glowAnimation, value: isGlowPeak)
            .opacity(isEnabled ? 1 : Opacity.disabled)
            .contentShape(outline)
            .onHover { hovering in
                withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) { isHovered = hovering }
            }
            .onAppear { isGlowPeak = glowAnimation != nil }
            .onChange(of: glowAnimation != nil) { _, pulses in isGlowPeak = pulses }
    }
}

#Preview("ChronoButtonStyle") {
    ThemePreviews {
        HStack(spacing: Spacing.lg) {
            Button("Pause (Space)") {}.buttonStyle(.chrono(.primary, glowing: true))
            Button("Start") {}.buttonStyle(.chrono(.primary))
            Button("Stop & Commit ⌘⏎") {}.buttonStyle(.chrono(.secondary))
            Button("Delete") {}.buttonStyle(.chrono(.destructive))
            Button("Rounded") {}.buttonStyle(.chrono(.secondary, shape: .rounded))
            Button("Disabled") {}.buttonStyle(.chrono(.primary)).disabled(true)
        }
    }
}
