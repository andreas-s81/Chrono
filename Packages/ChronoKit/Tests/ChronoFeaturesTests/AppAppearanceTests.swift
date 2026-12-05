import AppKit
import ChronoFeatures
import Testing

@Suite("AppAppearance")
struct AppAppearanceTests {
    @Test("Preparing the appearance registers all 8 bundled fonts")
    func registersFonts() {
        #expect(AppAppearance.registerFonts() == 8)
        #expect(NSFont(name: "HankenGrotesk-Regular", size: 14) != nil)
        #expect(NSFont(name: "JetBrainsMono-SemiBold", size: 14) != nil)
    }
}
