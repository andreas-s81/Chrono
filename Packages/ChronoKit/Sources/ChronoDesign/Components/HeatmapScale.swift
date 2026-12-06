import SwiftUI

/// The steps of a heatmap: the theme's accent at rising strength on a card (spec analytics D10). Step 0 is an empty
/// cell, drawn in `surfaceLow`; each step after it is the accent at the next of `strengths`.
public enum HeatmapScale {
    /// The accent's strength for steps 1 and up, chosen so that neighbouring steps stay 1.3:1 apart in both themes.
    public static let strengths: [Double] = [0.3, 0.5, 0.75, 1]

    /// The number of steps, empty included.
    public static var stepCount: Int { strengths.count + 1 }

    /// The opaque colour of `step` (clamped to the scale) as it is drawn on a card.
    public static func fill(step: Int, in theme: ChronoTheme) -> RGBA {
        let colors = theme.colors.rgba
        guard step > 0 else { return colors.surfaceLow }
        let strength = strengths[min(step, strengths.count) - 1]
        let accent = colors.accentPrimary
        let card = colors.surfaceContainer
        func mix(_ front: UInt8, _ back: UInt8) -> UInt8 {
            UInt8((Double(front) * strength + Double(back) * (1 - strength)).rounded())
        }
        return RGBA(
            red: mix(accent.red, card.red), green: mix(accent.green, card.green), blue: mix(accent.blue, card.blue))
    }
}
