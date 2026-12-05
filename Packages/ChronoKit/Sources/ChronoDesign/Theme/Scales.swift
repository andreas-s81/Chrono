import SwiftUI

/// The spacing scale in points (spec "Spacing, radius, elevation, motion").
public enum Spacing {
    public static let xxs: CGFloat = 2
    public static let xs: CGFloat = 4
    public static let sm: CGFloat = 6
    public static let md: CGFloat = 8
    public static let lg: CGFloat = 12
    public static let xl: CGFloat = 16
    public static let xxl: CGFloat = 20
    public static let xxxl: CGFloat = 24
    public static let huge: CGFloat = 32
}

/// Corner radii in points.
public enum Radius {
    /// Keycaps.
    public static let sm: CGFloat = 4
    /// Chips.
    public static let md: CGFloat = 6
    /// Buttons, inputs, rows.
    public static let lg: CGFloat = 8
    /// Cards.
    public static let xl: CGFloat = 12
    /// Hero card, popover.
    public static let xxl: CGFloat = 16
    /// Pills and dots: larger than any component, so SwiftUI clamps the shape to a capsule.
    public static let full: CGFloat = 1000
}

/// A drop shadow: a colour with its alpha, and a blur radius in points.
public struct Shadow: Sendable, Equatable {
    public let color: RGBA
    public let radius: CGFloat
}

/// Surfaces are separated by colour and a 1 pt border, not by shadows. These are the only two shadows.
public enum Elevation {
    /// The active primary button's glow: the accent at 25% and 16 pt at rest (`intensity` 0), up to 55%
    /// and 28 pt at the top of the pulse (`intensity` 1). Intensity is clamped to 0...1.
    public static func glow(theme: ChronoTheme, intensity: Double) -> Shadow {
        let amount = min(max(intensity, 0), 1)
        let accent = theme.colors.rgba.accentPrimary
        return Shadow(
            color: RGBA(red: accent.red, green: accent.green, blue: accent.blue, alpha: 0.25 + 0.30 * amount),
            radius: 16 + 12 * amount
        )
    }

    /// The menu bar popover: black at 50%, 24 pt.
    public static let popover = Shadow(color: RGBA(red: 0, green: 0, blue: 0, alpha: 0.5), radius: 24)
}

extension View {
    /// Draws one of the `Elevation` shadows.
    public func chronoShadow(_ shadow: Shadow) -> some View {
        self.shadow(color: Color(shadow.color), radius: shadow.radius)
    }
}
