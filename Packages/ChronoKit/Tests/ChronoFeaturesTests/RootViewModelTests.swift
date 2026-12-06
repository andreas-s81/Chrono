import ChronoCore
import ChronoDesign
import ChronoFeatures
import Foundation
import Testing

@Suite("RootViewModel")
@MainActor
struct RootViewModelTests {
    private let scratch: ScratchDefaults
    private let settings = InMemoryStores().settings

    init() throws {
        scratch = try ScratchDefaults()
    }

    private func model(settings: (any SettingsStore)? = nil) -> RootViewModel {
        RootViewModel(settings: settings ?? self.settings, defaults: scratch.defaults)
    }

    @Test("The root window is titled Chrono")
    func titleIsChrono() {
        #expect(model().title == "Chrono")
    }

    @Test("The root window starts in the default Obsidian theme")
    func themeDefaultsToObsidian() {
        #expect(model().theme == .obsidian)
    }

    @Test("The window starts on Live Tracker")
    func startsOnTracker() {
        #expect(model().selectedRoute == .tracker)
    }

    @Test("Selecting a route makes it the current one")
    func selectChangesRoute() {
        let model = model()

        model.select(.analytics)

        #expect(model.selectedRoute == .analytics)
    }

    @Test("The window reopens on the stored route")
    func restoresStoredRoute() {
        scratch.defaults.set("analytics", forKey: RootViewModel.lastRouteKey)

        #expect(model().selectedRoute == .analytics)
    }

    @Test("An unknown stored route opens Live Tracker")
    func unknownStoredRouteOpensTracker() {
        scratch.defaults.set("bogus", forKey: RootViewModel.lastRouteKey)

        #expect(model().selectedRoute == .tracker)
    }

    @Test("Selecting a route stores it for the next launch")
    func selectStoresRoute() {
        model().select(.timeline)

        #expect(scratch.defaults.string(forKey: "shell.lastRoute") == "timeline")
        #expect(model().selectedRoute == .timeline)
    }

    // MARK: Theme

    @Test("A stored theme is applied on load")
    func loadsStoredTheme() async throws {
        try await settings.setValue(ThemeID.tokyoNight, for: RootViewModel.themeKey)
        let model = model()

        await model.load()

        #expect(model.theme == .tokyoNight)
    }

    @Test("With no stored theme, load keeps Obsidian and writes nothing")
    func missingThemeKeepsObsidian() async throws {
        let model = model()

        await model.load()

        #expect(model.theme == .obsidian)
        #expect(try await settings.value(ThemeID.self, for: RootViewModel.themeKey) == nil)
    }

    @Test("An unreadable stored theme falls back to Obsidian and stays stored as it was")
    func unreadableThemeIsLeftAlone() async throws {
        try await settings.setValue("purple", for: RootViewModel.themeKey)
        let model = model()

        await model.load()

        #expect(model.theme == .obsidian)
        #expect(try await settings.value(String.self, for: RootViewModel.themeKey) == "purple")
    }

    @Test("A failing read falls back to Obsidian without an error to show")
    func failingReadKeepsObsidian() async {
        let model = model(settings: FailingSettingsStore(failsReads: true, failsWrites: false))

        await model.load()

        #expect(model.theme == .obsidian)
        #expect(model.saveError == nil)
    }

    @Test("Choosing a theme applies and stores it")
    func chooseStoresTheme() async throws {
        let model = model()

        await model.choose(.tokyoNight)

        #expect(model.theme == .tokyoNight)
        #expect(try await settings.value(ThemeID.self, for: RootViewModel.themeKey) == .tokyoNight)
        #expect(model.saveError == nil)
    }

    @Test("A failing save keeps the chosen theme and reports the error")
    func failingSaveKeepsThemeAndReports() async {
        let model = model(settings: FailingSettingsStore(failsReads: false, failsWrites: true))

        await model.choose(.tokyoNight)

        #expect(model.theme == .tokyoNight)
        #expect(model.saveError != nil)

        model.dismissSaveError()

        #expect(model.saveError == nil)
    }

    @Test("Toggling steps through every theme and wraps back to the first")
    func toggleCycles() async {
        let model = model()
        var seen = [model.theme]

        for _ in AppearanceTheme.allCases {
            await model.toggleTheme()
            seen.append(model.theme)
        }

        #expect(seen == AppearanceTheme.allCases + [AppearanceTheme.allCases[0]])
        #expect(Set(seen).count == AppearanceTheme.allCases.count)
    }

    @Test("A stored Catppuccin choice loads")
    func storedCatppuccinLoads() async throws {
        try await settings.setValue(ThemeID.catppuccin, for: RootViewModel.themeKey)
        let model = model()

        await model.load()

        #expect(model.theme == .catppuccin)
    }

    @Test("A load that finishes after the user chose a theme doesn't undo the choice")
    func lateLoadDoesNotOverrideChoice() async throws {
        try await settings.setValue(ThemeID.obsidian, for: RootViewModel.themeKey)
        let model = model()

        await model.choose(.tokyoNight)
        await model.load()

        #expect(model.theme == .tokyoNight)
    }
}
