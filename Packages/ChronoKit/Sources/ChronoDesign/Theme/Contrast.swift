import Foundation

/// WCAG 2.x contrast ratio between two colours, from 1:1 to 21:1.
public enum Contrast {
    /// The contrast ratio of `foreground` drawn on `background`.
    ///
    /// A translucent foreground is first composited over the background, as it would be drawn. The
    /// background is treated as opaque.
    public static func ratio(_ foreground: RGBA, _ background: RGBA) -> Double {
        let alpha = foreground.alpha
        func composite(_ front: UInt8, _ back: UInt8) -> Double {
            (Double(front) * alpha + Double(back) * (1 - alpha)) / 255
        }

        let front = luminance(
            composite(foreground.red, background.red),
            composite(foreground.green, background.green),
            composite(foreground.blue, background.blue)
        )
        let back = luminance(
            Double(background.red) / 255,
            Double(background.green) / 255,
            Double(background.blue) / 255
        )
        return (max(front, back) + 0.05) / (min(front, back) + 0.05)
    }

    /// Relative luminance of gamma-encoded sRGB channels in 0...1.
    private static func luminance(_ red: Double, _ green: Double, _ blue: Double) -> Double {
        0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    private static func linear(_ channel: Double) -> Double {
        channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }
}
