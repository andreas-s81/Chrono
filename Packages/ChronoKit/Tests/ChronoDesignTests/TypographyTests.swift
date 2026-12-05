import SwiftUI
import Testing

@testable import ChronoDesign

@Suite("Typography")
struct TypographyTests {
    /// The typography table from `spec/SPEC-design-system.md`.
    struct Expected: Sendable, CustomTestStringConvertible {
        let style: ChronoTextStyle
        let name: String
        let family: ChronoTextStyle.Family
        let size: CGFloat
        let weight: ChronoTextStyle.Weight
        var trackingEm: CGFloat = 0
        var lineHeight: CGFloat?
        var isUppercase = false
        var usesTabularFigures = false

        var testDescription: String { name }
    }

    static let table: [Expected] = [
        Expected(
            style: .hero, name: "hero", family: .jetBrainsMono, size: 72, weight: .semibold, usesTabularFigures: true),
        Expected(
            style: .popoverClock, name: "popoverClock", family: .jetBrainsMono, size: 40, weight: .semibold,
            usesTabularFigures: true),
        Expected(
            style: .metric, name: "metric", family: .jetBrainsMono, size: 24, weight: .bold, usesTabularFigures: true),
        Expected(
            style: .sectionHeader, name: "sectionHeader", family: .hankenGrotesk, size: 18, weight: .semibold,
            trackingEm: -0.015),
        Expected(style: .body, name: "body", family: .hankenGrotesk, size: 14, weight: .regular, lineHeight: 1.4),
        Expected(style: .bodyEmphasis, name: "bodyEmphasis", family: .hankenGrotesk, size: 14, weight: .medium),
        Expected(style: .caption, name: "caption", family: .hankenGrotesk, size: 12, weight: .regular),
        Expected(
            style: .monoCaption, name: "monoCaption", family: .jetBrainsMono, size: 12, weight: .medium,
            usesTabularFigures: true),
        Expected(
            style: .label, name: "label", family: .hankenGrotesk, size: 11, weight: .semibold, trackingEm: 0.05,
            isUppercase: true),
        Expected(style: .micro, name: "micro", family: .hankenGrotesk, size: 10, weight: .medium),
    ]

    @Test("Each style matches the spec table", arguments: table)
    func styleMatchesSpec(expected: Expected) {
        let style = expected.style

        #expect(style.name == expected.name)
        #expect(style.family == expected.family)
        #expect(style.size == expected.size)
        #expect(style.weight == expected.weight)
        #expect(style.trackingEm == expected.trackingEm)
        #expect(style.lineHeight == expected.lineHeight)
        #expect(style.isUppercase == expected.isUppercase)
        #expect(style.usesTabularFigures == expected.usesTabularFigures)
    }

    @Test("allStyles lists the 10 spec styles in table order")
    func allStylesListsTen() {
        #expect(ChronoTextStyle.allStyles.map(\.name) == Self.table.map(\.name))
    }

    @Test("Mono styles use JetBrains Mono with tabular figures; the rest use Hanken Grotesk")
    func familiesAndFigures() {
        let mono: Set = ["hero", "popoverClock", "metric", "monoCaption"]

        for style in ChronoTextStyle.allStyles {
            let isMono = mono.contains(style.name)
            #expect(style.family == (isMono ? .jetBrainsMono : .hankenGrotesk), "\(style.name)")
            #expect(style.usesTabularFigures == isMono, "\(style.name)")
        }
    }

    @Test("The PostScript name joins family and weight")
    func postScriptName() {
        #expect(ChronoTextStyle.hero.postScriptName == "JetBrainsMono-SemiBold")
        #expect(ChronoTextStyle.body.postScriptName == "HankenGrotesk-Regular")
        #expect(ChronoTextStyle.metric.postScriptName == "JetBrainsMono-Bold")
        #expect(ChronoTextStyle.bodyEmphasis.postScriptName == "HankenGrotesk-Medium")
    }

    @Test("Tracking in points is the em value times the size")
    func trackingInPoints() {
        #expect(abs(ChronoTextStyle.label.tracking - 0.55) < 0.0001)
        #expect(abs(ChronoTextStyle.sectionHeader.tracking - -0.27) < 0.0001)
        #expect(ChronoTextStyle.body.tracking == 0)
    }

    @Test("With the bundled fonts, a style uses its PostScript name at a fixed size")
    func bundledFont() {
        let font = ChronoTextStyle.caption.font(usingBundledFonts: true)

        #expect(font == Font.custom("HankenGrotesk-Regular", fixedSize: 12))
    }

    @Test("A tabular style adds monospaced digits to the bundled font")
    func bundledTabularFont() {
        let font = ChronoTextStyle.hero.font(usingBundledFonts: true)

        #expect(font == Font.custom("JetBrainsMono-SemiBold", fixedSize: 72).monospacedDigit())
    }

    @Test("Without the bundled fonts, a sans style falls back to SF Pro")
    func sansFallback() {
        let font = ChronoTextStyle.label.font(usingBundledFonts: false)

        #expect(font == Font.system(size: 11, weight: .semibold, design: .default))
    }

    @Test("Without the bundled fonts, a mono style falls back to SF Mono")
    func monoFallback() {
        let font = ChronoTextStyle.metric.font(usingBundledFonts: false)

        #expect(font == Font.system(size: 24, weight: .bold, design: .monospaced).monospacedDigit())
    }

    @Test("Every weight maps to the matching SwiftUI weight")
    func weightMapping() {
        #expect(ChronoTextStyle.Weight.regular.fontWeight == .regular)
        #expect(ChronoTextStyle.Weight.medium.fontWeight == .medium)
        #expect(ChronoTextStyle.Weight.semibold.fontWeight == .semibold)
        #expect(ChronoTextStyle.Weight.bold.fontWeight == .bold)
    }
}
