import ChronoCore
import ChronoDesign
import Testing

@testable import ChronoFeatures

/// The user's theme choice (ChronoCore) and design-system's themes stay one-to-one (foundation resolved decision 9).
@Suite("Appearance theme")
struct AppearanceThemeTests {
    @Test("Each choice draws the design theme of the same name, and maps back to itself")
    func roundTrip() {
        #expect(AppearanceTheme.allCases.map(\.designID) == ThemeID.allCases)
        for choice in AppearanceTheme.allCases {
            #expect(choice.design.id == choice.designID)
            #expect(choice.designID.appearance == choice)
        }
    }

    @Test("The raw values match ThemeID's, so a theme stored before revision 3 reads back the same")
    func storedValuesCarryOver() {
        #expect(AppearanceTheme.allCases.map(\.rawValue) == ThemeID.allCases.map(\.rawValue))
    }
}
