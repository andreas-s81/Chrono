import ChronoDesign
import SwiftUI
import Testing

@Suite("Colour tokens")
struct TokenTests {
    @Test("Every token matches the spec table", arguments: ThemeID.allCases)
    func everyTokenMatchesSpec(theme: ThemeID) {
        let tokens = ChronoTheme.theme(for: theme).colors.rgba.tokens
        let actual = Dictionary(uniqueKeysWithValues: tokens.map { ($0.name, $0.rgba) })

        for row in TokenFixture.rows {
            #expect(actual[row.name] == row.value(for: theme), "\(theme).\(row.name)")
        }
    }

    @Test("The fixture and the theme list the same 16 tokens")
    func fixtureCoversEveryToken() {
        let fixtureNames = TokenFixture.rows.map(\.name)

        #expect(fixtureNames.count == 16)
        for theme in ThemeID.allCases {
            #expect(ChronoTheme.theme(for: theme).colors.rgba.tokens.map(\.name) == fixtureNames, "\(theme)")
        }
    }

    @Test("Each theme carries its own id", arguments: ThemeID.allCases)
    func themeCarriesItsID(theme: ThemeID) {
        #expect(ChronoTheme.theme(for: theme).id == theme)
    }

    @Test("onAccent equals the theme's surfaceBase", arguments: ThemeID.allCases)
    func onAccentIsSurfaceBase(theme: ThemeID) {
        let values = ChronoTheme.theme(for: theme).colors.rgba

        #expect(values.onAccent == values.surfaceBase)
    }

    @Test("A token resolves to a SwiftUI colour with the token's channels")
    func tokenResolvesToColor() {
        let resolved = ChronoTheme.obsidian.colors.accentPrimary.resolve(in: EnvironmentValues())

        #expect(Int((resolved.red * 255).rounded()) == 0xff)
        #expect(Int((resolved.green * 255).rounded()) == 0x6b)
        #expect(Int((resolved.blue * 255).rounded()) == 0x35)
        #expect(resolved.opacity == 1)
    }

    @Test("A translucent token keeps its alpha as a SwiftUI colour")
    func translucentTokenKeepsAlpha() {
        let resolved = ChronoTheme.obsidian.colors.borderSubtle.resolve(in: EnvironmentValues())

        #expect(abs(Double(resolved.opacity) - 0.08) < 0.001)
    }

    @Test("Tint helpers apply 20% fill and 35% border opacity")
    func tintHelpers() {
        let accent = ChronoTheme.tokyoNight.colors.accentPrimary

        let fill = accent.tintFill.resolve(in: EnvironmentValues())
        let border = accent.tintBorder.resolve(in: EnvironmentValues())

        #expect(abs(Double(fill.opacity) - 0.20) < 0.001)
        #expect(abs(Double(border.opacity) - 0.35) < 0.001)
    }

    @Test("The tag palette has the 8 spec presets")
    func tagPaletteMatchesSpec() {
        #expect(TagPalette.presets == TokenFixture.tagPalette)
    }

    @Test("Every tag preset is a valid colour")
    func tagPresetsParse() {
        for preset in TagPalette.presets {
            #expect(RGBA(hex: preset) != nil, "\(preset)")
        }
    }
}
