import ChronoDesign
import ChronoFeatures
import Testing

@Suite("RootViewModel")
@MainActor
struct RootViewModelTests {
    @Test("The root window is titled Chrono")
    func titleIsChrono() {
        #expect(RootViewModel().title == "Chrono")
    }

    @Test("The root window starts in the default Obsidian theme")
    func themeDefaultsToObsidian() {
        #expect(RootViewModel().theme == .obsidian)
    }
}
