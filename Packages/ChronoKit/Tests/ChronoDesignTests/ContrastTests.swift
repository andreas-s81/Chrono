import ChronoDesign
import Testing

/// WCAG AA pairs from spec "Accessibility". Each failure names the theme and both tokens.
@Suite("Contrast")
struct ContrastTests {
    private static let minimum = 4.5

    private static var surfaces: [(String, KeyPath<ColorValues, RGBA>)] {
        [
            ("surfaceBase", \.surfaceBase),
            ("surfaceLow", \.surfaceLow),
            ("surfaceContainer", \.surfaceContainer),
            ("surfaceHigh", \.surfaceHigh),
        ]
    }

    @Test("Text tokens reach 4.5:1 on all four surfaces", arguments: ThemeID.allCases)
    func textOnSurfaces(theme: ThemeID) {
        let values = ChronoTheme.theme(for: theme).colors.rgba
        let texts: [(String, KeyPath<ColorValues, RGBA>)] = [
            ("textPrimary", \.textPrimary),
            ("textSecondary", \.textSecondary),
            ("textMuted", \.textMuted),
        ]

        for (textName, text) in texts {
            for (surfaceName, surface) in Self.surfaces {
                let ratio = Contrast.ratio(values[keyPath: text], values[keyPath: surface])
                #expect(ratio >= Self.minimum, "\(theme): \(textName) on \(surfaceName) is \(ratio)")
            }
        }
    }

    @Test("Accents and status colours reach 4.5:1 on base and container", arguments: ThemeID.allCases)
    func accentsOnSurfaces(theme: ThemeID) {
        let values = ChronoTheme.theme(for: theme).colors.rgba
        let foregrounds: [(String, KeyPath<ColorValues, RGBA>)] = [
            ("accentPrimary", \.accentPrimary),
            ("accentSecondary", \.accentSecondary),
            ("accentTertiary", \.accentTertiary),
            ("statusSuccess", \.statusSuccess),
            ("statusWarning", \.statusWarning),
        ]
        let backgrounds: [(String, KeyPath<ColorValues, RGBA>)] = [
            ("surfaceBase", \.surfaceBase),
            ("surfaceContainer", \.surfaceContainer),
        ]

        for (foregroundName, foreground) in foregrounds {
            for (backgroundName, background) in backgrounds {
                let ratio = Contrast.ratio(values[keyPath: foreground], values[keyPath: background])
                #expect(ratio >= Self.minimum, "\(theme): \(foregroundName) on \(backgroundName) is \(ratio)")
            }
        }
    }

    @Test("onAccent reaches 4.5:1 on accentPrimary", arguments: ThemeID.allCases)
    func onAccentOnAccent(theme: ThemeID) {
        let values = ChronoTheme.theme(for: theme).colors.rgba

        let ratio = Contrast.ratio(values.onAccent, values.accentPrimary)

        #expect(ratio >= Self.minimum, "\(theme): onAccent on accentPrimary is \(ratio)")
    }

    @Test("White on black is 21:1")
    func whiteOnBlack() {
        let ratio = Contrast.ratio(RGBA(red: 255, green: 255, blue: 255), RGBA(red: 0, green: 0, blue: 0))

        #expect(abs(ratio - 21) < 0.0001)
    }

    @Test("The ratio is the same whichever colour is in front, for opaque colours")
    func ratioIsSymmetricForOpaqueColours() {
        let light = RGBA(red: 0xf4, green: 0xf4, blue: 0xf6)
        let dark = RGBA(red: 0x12, green: 0x13, blue: 0x18)

        #expect(Contrast.ratio(light, dark) == Contrast.ratio(dark, light))
    }

    @Test("Mid grey #777777 on white is about 4.48:1")
    func knownGreyOnWhite() {
        let ratio = Contrast.ratio(RGBA(red: 0x77, green: 0x77, blue: 0x77), RGBA(red: 255, green: 255, blue: 255))

        #expect(abs(ratio - 4.48) < 0.01)
    }

    @Test("A translucent foreground is composited over the background first")
    func translucentForegroundIsComposited() {
        let halfWhite = RGBA(red: 255, green: 255, blue: 255, alpha: 0.5)
        let black = RGBA(red: 0, green: 0, blue: 0)
        // 50% white over black composites to 127.5 per channel, so it lands between the two extremes.
        let midGrey = RGBA(red: 128, green: 128, blue: 128)

        let ratio = Contrast.ratio(halfWhite, black)

        #expect(abs(ratio - Contrast.ratio(midGrey, black)) < 0.05)
        #expect(ratio < 21)
    }

    @Test("A fully transparent foreground has no contrast")
    func transparentForegroundHasNoContrast() {
        let clear = RGBA(red: 255, green: 255, blue: 255, alpha: 0)
        let black = RGBA(red: 0, green: 0, blue: 0)

        #expect(Contrast.ratio(clear, black) == 1)
    }
}
