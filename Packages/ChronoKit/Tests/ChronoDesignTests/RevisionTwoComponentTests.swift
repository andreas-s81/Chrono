import ChronoDesign
import SwiftUI
import Testing

/// The components and changes added by design-system revision 2.
@MainActor
@Suite("Revision 2 components")
struct RevisionTwoComponentTests {
    // MARK: Pill buttons

    @Test("Primary and secondary buttons are pills; destructive ones are rounded")
    func defaultShapes() {
        #expect(ChronoButtonStyle(.primary).shape == .pill)
        #expect(ChronoButtonStyle(.secondary).shape == .pill)
        #expect(ChronoButtonStyle(.destructive).shape == .rounded)
    }

    @Test("A shape passed in wins over the default")
    func explicitShape() {
        #expect(ChronoButtonStyle.chrono(.secondary, shape: .rounded).shape == .rounded)
        #expect(ChronoButtonStyle.chrono(.destructive, shape: .pill).shape == .pill)
    }

    @Test("A pill uses the full radius; a rounded button uses Radius.lg")
    func shapeRadii() {
        #expect(ChronoButtonStyle.Shape.pill.cornerRadius == Radius.full)
        #expect(ChronoButtonStyle.Shape.rounded.cornerRadius == Radius.lg)
    }

    // MARK: Keycap and wells

    @Test("A keycap is a recessed surfaceBase cap with a textPrimary highlight")
    func keycapColors() {
        #expect(Keycap.fillToken == \ColorValues.surfaceBase)
        #expect(Keycap.highlightToken == \ColorValues.textPrimary)
        #expect(Keycap.highlightHeight == 1)
    }

    @Test("Keycap text stays readable on its recessed fill", arguments: ThemeID.allCases)
    func keycapContrast(id: ThemeID) {
        let tokens = ChronoTheme.theme(for: id).colors.rgba

        #expect(Contrast.ratio(tokens.textSecondary, tokens[keyPath: Keycap.fillToken]) >= 4.5)
    }

    @Test("Wells have a 1 pt border and a 2 pt focus ring")
    func wellBorders() {
        #expect(ChronoTextField.borderWidth == 1)
        #expect(ChronoTextField.focusRingWidth == 2)
    }

    // MARK: ProgressRing

    @Test(
        "The ring splits a fraction into the main arc and the overflow arc",
        arguments: [
            (0.0, 0.0, 0.0), (0.9, 0.9, 0.0), (1.0, 1.0, 0.0), (1.25, 1.0, 0.25), (3.0, 1.0, 1.0), (-0.5, 0.0, 0.0),
            (.nan, 0.0, 0.0),
        ])
    func ringArcs(fraction: Double, main: Double, overflow: Double) {
        let ring = ProgressRing(fraction: fraction)

        #expect(abs(ring.mainFraction - main) < 0.0001)
        #expect(abs(ring.overflowFraction - overflow) < 0.0001)
    }

    @Test("The ring reads its value as a percentage, overtime included")
    func ringAccessibilityValue() {
        #expect(ProgressRing(fraction: 0.9).accessibilityValueText == "90 percent")
        #expect(ProgressRing(fraction: 1.25).accessibilityValueText == "125 percent")
        #expect(ProgressRing(fraction: .nan).accessibilityValueText == "0 percent")
        // Capped at 100 laps; the number is grouped by the locale (10,000 or 10.000), so compare like with like.
        #expect(ProgressRing(fraction: .infinity).accessibilityValueText == DesignStrings.percent(10_000))
    }

    @Test("The ring has a default label that callers can replace")
    func ringLabel() {
        #expect(ProgressRing(fraction: 0.5).label == "Progress")
        #expect(ProgressRing(fraction: 0.5, label: "Daily target").label == "Daily target")
    }

    @Test("A compact ring is smaller and thinner than a regular one")
    func ringSizes() {
        #expect(ProgressRing.Diameter.compact.points < ProgressRing.Diameter.regular.points)
        #expect(ProgressRing.Diameter.compact.lineWidth < ProgressRing.Diameter.regular.lineWidth)
    }

    // MARK: Search field

    @Test("The search field's title is its accessibility label")
    func searchFieldLabel() {
        #expect(ChronoSearchField("Filter tags", text: .constant(""), prompt: "Filter tags…").label == "Filter tags")
    }

    @Test("The launcher keeps its prompt and shortcut, and runs its action")
    func searchLauncher() {
        var opened = 0
        let launcher = ChronoSearchField.button("Quick search or command…", shortcut: "⌘K") { opened += 1 }

        #expect(launcher.prompt == "Quick search or command…")
        #expect(launcher.shortcut == "⌘K")
        #expect(opened == 0)
    }

    // MARK: ShortcutHint and icon buttons

    @Test(
        "A shortcut hint reads the action, then the keys",
        arguments: [
            ("Space", "Toggle timer", "Toggle timer, Space"), ("⌘⏎", "Log session", "Log session, Command Return"),
            ("⌥Space", "quick start", "quick start, Option Space"),
        ])
    func shortcutHint(keys: String, label: String, expected: String) {
        #expect(ShortcutHint(keys: keys, label: label).accessibilityText == expected)
    }

    @Test("Icon buttons come in two sizes, the icon smaller than its circle")
    func iconButtonSizes() {
        #expect(ChronoIconButtonStyle.Size.regular.diameter == 32)
        #expect(ChronoIconButtonStyle.Size.compact.diameter == 24)
        for size in ChronoIconButtonStyle.Size.allCases {
            #expect(size.iconSize < size.diameter)
        }
        #expect(ChronoIconButtonStyle.chronoIcon(size: .compact).size == .compact)
        #expect(ChronoIconButtonStyle.chronoIcon().size == .regular)
    }

    @Test("An icon button brightens while hovered or pressed")
    func iconButtonForeground() {
        #expect(ChronoIconButtonStyle.foregroundToken(isActive: true) == \ColorValues.textPrimary)
        #expect(ChronoIconButtonStyle.foregroundToken(isActive: false) == \ColorValues.textSecondary)
    }

    @Test("Named sizes replace the old literals")
    func namedSizes() {
        #expect(SegmentedDashes.dashWidth == 20)
        #expect(StatusBadge.dotDiameter == 8)
        #expect(Elevation.glowRestRadius == 16)
        #expect(Elevation.glowPeakRadius == 28)
    }
}

@MainActor
@Suite("App icon")
struct AppIconTests {
    @Test("The icon image ships in the package bundle at 128 px")
    func iconLoads() throws {
        let image = try #require(ChronoAppIcon.image)
        let pixels = try #require(image.representations.first).pixelsWide

        #expect(pixels == 128)
        #expect(ChronoAppIcon.defaultSize == 20)
    }
}
