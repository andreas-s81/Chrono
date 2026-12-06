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

/// Opacities in 0...1 (spec revision 2, "Adopted" 1). Components read these instead of literal opacities.
public enum Opacity {
    /// A disabled control fades to this.
    public static let disabled = 0.4
    /// A hovered row's `surfaceHigh` fill.
    public static let hover = 0.6
    /// The fill of tinted badges and pills.
    public static let tintFill = 0.2
    /// The border of tinted badges and pills.
    public static let tintBorder = 0.35
    /// The glowing button's accent shadow at rest.
    public static let glowRest = 0.25
    /// The glowing button's accent shadow at the top of its pulse.
    public static let glowPeak = 0.55
    /// The recording dot at the bottom of its pulse.
    public static let pulseDotMinimum = 0.4
    /// The fill of a timeline block the legend filter has set aside.
    public static let blockDimmed = 0.08
    /// The 1 pt highlight along a keycap's top edge.
    public static let keycapHighlight = 0.1
    /// A chart mark set back behind the others: a bar off the hovered day, the "other" slice.
    public static let chartMuted = 0.45
}

/// A drop shadow: a colour with its alpha, and a blur radius in points.
public struct Shadow: Sendable, Equatable {
    public let color: RGBA
    public let radius: CGFloat
}

/// Surfaces are separated by colour and a 1 pt border, not by shadows. These are the only two shadows.
public enum Elevation {
    /// The glow's blur radius at rest.
    public static let glowRestRadius: CGFloat = 16
    /// The glow's blur radius at the top of its pulse.
    public static let glowPeakRadius: CGFloat = 28

    /// The active primary button's glow: the accent at `Opacity.glowRest` and `glowRestRadius` at rest
    /// (`intensity` 0), up to `Opacity.glowPeak` and `glowPeakRadius` at the top of the pulse (`intensity` 1).
    /// Intensity is clamped to 0...1.
    public static func glow(theme: ChronoTheme, intensity: Double) -> Shadow {
        let amount = min(max(intensity, 0), 1)
        let accent = theme.colors.rgba.accentPrimary
        let alpha = Opacity.glowRest + (Opacity.glowPeak - Opacity.glowRest) * amount
        return Shadow(
            color: RGBA(red: accent.red, green: accent.green, blue: accent.blue, alpha: alpha),
            radius: glowRestRadius + (glowPeakRadius - glowRestRadius) * amount
        )
    }

    /// No shadow, for a button that doesn't glow.
    public static let none = Shadow(color: RGBA(red: 0, green: 0, blue: 0, alpha: 0), radius: 0)

    /// The menu bar popover: black at 50%, 24 pt.
    public static let popover = Shadow(color: RGBA(red: 0, green: 0, blue: 0, alpha: 0.5), radius: 24)
}

extension View {
    /// Draws one of the `Elevation` shadows.
    public func chronoShadow(_ shadow: Shadow) -> some View {
        self.shadow(color: Color(shadow.color), radius: shadow.radius)
    }
}
