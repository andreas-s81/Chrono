import ChronoDesign
import SwiftUI
import Testing

@MainActor
@Suite("Control components")
struct ControlComponentTests {
    // MARK: ChronoButtonStyle

    @Test("Each button variant resolves to its fill, text and border tokens", arguments: ThemeID.allCases)
    func buttonColors(id: ThemeID) {
        let theme = ChronoTheme.theme(for: id)
        let tokens = theme.colors.rgba

        let primary = ChronoButtonStyle.resolvedColors(for: .primary, theme: theme)
        let secondary = ChronoButtonStyle.resolvedColors(for: .secondary, theme: theme)
        let destructive = ChronoButtonStyle.resolvedColors(for: .destructive, theme: theme)

        #expect(primary == .init(fill: tokens.accentPrimary, text: tokens.onAccent, border: nil))
        #expect(secondary == .init(fill: tokens.surfaceHigh, text: tokens.textPrimary, border: tokens.borderSubtle))
        #expect(destructive == .init(fill: tokens.statusDanger, text: tokens.onAccent, border: nil))
    }

    @Test("Every button variant's text reaches 4.5:1 on its fill", arguments: ThemeID.allCases)
    func buttonTextContrast(id: ThemeID) {
        let theme = ChronoTheme.theme(for: id)

        for variant in ChronoButtonStyle.Variant.allCases {
            let colors = ChronoButtonStyle.resolvedColors(for: variant, theme: theme)
            let ratio = Contrast.ratio(colors.text, colors.fill)
            #expect(ratio >= 4.5, "\(id) \(variant): \(ratio)")
        }
    }

    @Test("A glowing button pulses only without Reduce Motion")
    func glowRespectsReduceMotion() {
        #expect(
            ChronoButtonStyle.glowAnimation(glowing: true, reduceMotion: false)
                == Motion.animation(Motion.pulseGlow, reduceMotion: false))
        #expect(ChronoButtonStyle.glowAnimation(glowing: true, reduceMotion: true) == nil)
        #expect(ChronoButtonStyle.glowAnimation(glowing: false, reduceMotion: false) == nil)
        #expect(ChronoButtonStyle.glowAnimation(glowing: false, reduceMotion: true) == nil)
    }

    @Test(".chrono(_:glowing:) builds the style with its variant and glow")
    func buttonStyleFactory() {
        let style: ChronoButtonStyle = .chrono(.primary, glowing: true)

        #expect(style.variant == .primary)
        #expect(style.glowing)
        #expect(!ChronoButtonStyle.chrono(.secondary).glowing)
    }

    // MARK: ChronoSegmentedControl

    private let grid = ["15m", "30m", "60m"]

    @Test("→ moves the selection one option right")
    func moveRight() {
        #expect(ChronoSegmentedControl<String>.moved("15m", by: 1, in: grid) == "30m")
    }

    @Test("← moves the selection one option left")
    func moveLeft() {
        #expect(ChronoSegmentedControl<String>.moved("60m", by: -1, in: grid) == "30m")
    }

    @Test("Moving past either end stays on the end option")
    func moveStaysInBounds() {
        #expect(ChronoSegmentedControl<String>.moved("60m", by: 1, in: grid) == "60m")
        #expect(ChronoSegmentedControl<String>.moved("15m", by: -1, in: grid) == "15m")
        #expect(ChronoSegmentedControl<String>.moved("30m", by: 5, in: grid) == "60m")
    }

    @Test("A selection that isn't an option moves to the first option")
    func moveFromUnknownSelection() {
        #expect(ChronoSegmentedControl<String>.moved("5m", by: 1, in: grid) == "15m")
    }

    @Test("With no options, the selection stays as it is")
    func moveWithNoOptions() {
        #expect(ChronoSegmentedControl<String>.moved("15m", by: 1, in: []) == "15m")
    }

    @Test("The segmented control carries its accessibility label and option titles")
    func segmentedLabels() {
        let control = ChronoSegmentedControl(
            "Grid size", selection: .constant(15), options: [15, 30, 60], title: { "\($0)m" })

        #expect(control.label == "Grid size")
        #expect(control.title(30) == "30m")
    }

    @Test("Without a title closure, options are described as they are")
    func segmentedDefaultTitle() {
        let control = ChronoSegmentedControl("Range", selection: .constant("7D"), options: ["7D", "30D"])

        #expect(control.title("30D") == "30D")
    }

    // MARK: ChronoTextField

    @Test("The text field's border is the accent when focused and subtle otherwise")
    func textFieldBorder() {
        #expect(ChronoTextField.borderToken(isFocused: true) == \ColorValues.accentPrimary)
        #expect(ChronoTextField.borderToken(isFocused: false) == \ColorValues.borderSubtle)
    }

    @Test("The text field's title is its accessibility label")
    func textFieldLabel() {
        #expect(ChronoTextField("Current focus item", text: .constant("")).label == "Current focus item")
    }
}
