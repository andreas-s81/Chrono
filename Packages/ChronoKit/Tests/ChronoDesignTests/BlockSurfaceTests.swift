import ChronoDesign
import Testing

/// A timeline block must stay readable whatever colour its tag has (spec timeline D14, NFR QA6).
@Suite("BlockSurface contrast")
struct BlockSurfaceTests {
    /// The canvas the blocks lie on.
    private static var canvas: KeyPath<ColorValues, RGBA> { \.surfaceBase }

    private static func composite(_ front: RGBA, _ back: RGBA, opacity: Double) -> RGBA {
        func mix(_ a: UInt8, _ b: UInt8) -> UInt8 {
            UInt8((Double(a) * opacity + Double(b) * (1 - opacity)).rounded())
        }
        return RGBA(
            red: mix(front.red, back.red), green: mix(front.green, back.green), blue: mix(front.blue, back.blue))
    }

    @Test(
        "The block's text reaches 4.5:1 on the lightest, darkest and the theme's own tints", arguments: ThemeID.allCases
    )
    func text(theme: ThemeID) {
        let values = ChronoTheme.theme(for: theme).colors.rgba
        let colors = [
            RGBA(red: 255, green: 255, blue: 255), RGBA(red: 0, green: 0, blue: 0),
            RGBA(red: 255, green: 255, blue: 0), values.accentPrimary, values.textMuted,
        ]
        for color in colors {
            for emphasis in BlockSurface.Emphasis.allCases {
                let fill = Self.composite(color, values[keyPath: Self.canvas], opacity: emphasis.fillOpacity)
                let ratio = Contrast.ratio(values[keyPath: BlockSurface.textToken], fill)
                #expect(ratio >= 4.5, "\(theme) \(emphasis) \(color): \(ratio)")
            }
        }
    }

    @Test("Selection and dimming don't strengthen the fill")
    func fills() {
        let strongest = BlockSurface.Emphasis.allCases.map(\.fillOpacity).max()
        #expect(strongest == Opacity.tintFill)
        #expect(BlockSurface.Emphasis.dimmed.fillOpacity < Opacity.tintFill)
    }
}
