import ChronoDesign
import SwiftUI
import Testing

@Suite("Theme switching")
struct ThemeSwitchingTests {
    @Test("theme(for:) returns the matching theme for every ThemeID", arguments: ThemeID.allCases)
    func themeForID(id: ThemeID) {
        #expect(ChronoTheme.theme(for: id).id == id)
    }

    @Test("Every theme differs from the others")
    func themesDiffer() {
        let themes = ThemeID.allCases.map { ChronoTheme.theme(for: $0) }

        for (index, theme) in themes.enumerated() {
            #expect(!themes.dropFirst(index + 1).contains(theme), "\(theme.id) matches a later theme")
        }
    }

    @Test("The environment defaults to Obsidian")
    func environmentDefault() {
        #expect(EnvironmentValues().chronoTheme == .obsidian)
    }

    @Test("Changing the injected ThemeID changes the resolved theme", arguments: ThemeID.allCases)
    func injectedThemeResolves(id: ThemeID) {
        var environment = EnvironmentValues()

        environment.chronoTheme = .theme(for: id)

        #expect(environment.chronoTheme.id == id)
        #expect(environment.chronoTheme == ChronoTheme.theme(for: id))
    }

    @Test("ThemeID round-trips through its stored raw value", arguments: ThemeID.allCases)
    func rawValueRoundTrip(id: ThemeID) {
        #expect(ThemeID(rawValue: id.rawValue) == id)
    }
}
