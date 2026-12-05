import SwiftUI

/// Chrono's button look: `.buttonStyle(.chrono(.primary, glowing: isRecording))`.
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

    public init(_ variant: Variant, glowing: Bool = false) {
        self.variant = variant
        self.glowing = glowing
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
        ChronoButton(configuration: configuration, variant: variant, glowing: glowing)
    }
}

extension ButtonStyle where Self == ChronoButtonStyle {
    /// `.buttonStyle(.chrono(.primary, glowing: true))`.
    public static func chrono(_ variant: ChronoButtonStyle.Variant, glowing: Bool = false) -> ChronoButtonStyle {
        ChronoButtonStyle(variant, glowing: glowing)
    }
}

private struct ChronoButton: View {
    let configuration: ButtonStyleConfiguration
    let variant: ChronoButtonStyle.Variant
    let glowing: Bool

    @Environment(\.chronoTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false
    @State private var isGlowPeak = false

    var body: some View {
        let colors = ChronoButtonStyle.resolvedColors(for: variant, theme: theme)
        let glowAnimation = ChronoButtonStyle.glowAnimation(glowing: glowing, reduceMotion: reduceMotion)
        let shape = RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
        configuration.label
            .chronoFont(.bodyEmphasis)
            .foregroundStyle(Color(colors.text))
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.md)
            .background(Color(colors.fill), in: shape)
            .overlay {
                if let border = colors.border { shape.strokeBorder(Color(border), lineWidth: 1) }
            }
            .brightness(configuration.isPressed ? -0.06 : isHovered && isEnabled ? 0.06 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .chronoShadow(
                glowing
                    ? Elevation.glow(theme: theme, intensity: isGlowPeak ? 1 : 0)
                    : Shadow(color: RGBA(red: 0, green: 0, blue: 0, alpha: 0), radius: 0)
            )
            .animation(glowAnimation, value: isGlowPeak)
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(shape)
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
            Button("Disabled") {}.buttonStyle(.chrono(.primary)).environment(\.isEnabled, false)
        }
    }
}
