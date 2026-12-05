import ChronoDesign
import SwiftUI
import Testing

@Suite("Colour hex parsing")
struct ColorHexTests {
    @Test("Lowercase #RRGGBB parses to opaque channels")
    func lowercaseSixDigits() {
        #expect(RGBA(hex: "#ff6b35") == RGBA(red: 0xff, green: 0x6b, blue: 0x35))
    }

    @Test("Uppercase #RRGGBB parses the same")
    func uppercaseSixDigits() {
        #expect(RGBA(hex: "#FF6B35") == RGBA(red: 0xff, green: 0x6b, blue: 0x35))
    }

    @Test("#RRGGBBAA parses the alpha byte")
    func eightDigits() throws {
        let rgba = try #require(RGBA(hex: "#ff6b3580"))

        #expect(rgba.red == 0xff)
        #expect(rgba.green == 0x6b)
        #expect(rgba.blue == 0x35)
        #expect(abs(rgba.alpha - 128.0 / 255.0) < 0.0001)
    }

    @Test(
        "Invalid input gives nil",
        arguments: ["ff6b35", "#ff6b3", "#gg0000", "", "#", "#ff6b35801", "#ff6b35 ", " #ff6b35", "#+f6b35"]
    )
    func invalidInput(hex: String) {
        #expect(RGBA(hex: hex) == nil)
    }

    @Test("An opaque colour formats as lowercase #rrggbb")
    func hexStringOpaque() {
        #expect(RGBA(red: 0xff, green: 0x6b, blue: 0x35).hexString == "#ff6b35")
        #expect(RGBA(red: 0, green: 0x0d, blue: 0x12).hexString == "#000d12")
    }

    @Test("A translucent colour formats as #rrggbbaa with the alpha rounded to a byte")
    func hexStringTranslucent() {
        #expect(RGBA(red: 255, green: 255, blue: 255, alpha: 0.08).hexString == "#ffffff14")
        #expect(RGBA(red: 52, green: 56, blue: 76, alpha: 0.60).hexString == "#34384c99")
    }

    @Test("Formatting then parsing gives the same opaque colour")
    func hexStringRoundTrips() {
        let color = RGBA(red: 0x4e, green: 0xa8, blue: 0xde)

        #expect(RGBA(hex: color.hexString) == color)
    }

    @Test("Color(hex:) gives a colour for valid input")
    func colorFromValidHex() throws {
        let color = try #require(Color(hex: "#4ea8de"))
        let resolved = color.resolve(in: EnvironmentValues())

        #expect(Int((resolved.red * 255).rounded()) == 0x4e)
        #expect(Int((resolved.green * 255).rounded()) == 0xa8)
        #expect(Int((resolved.blue * 255).rounded()) == 0xde)
    }

    @Test("Color(hex:) gives nil for invalid input")
    func colorFromInvalidHex() {
        #expect(Color(hex: "#gg0000") == nil)
    }
}
