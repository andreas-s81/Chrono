import ChronoDesign
import Foundation
import SwiftUI
import Testing

@Suite("Spacing, radius and elevation scales")
struct ScaleTests {
    @Test("Spacing matches the spec scale")
    func spacing() {
        let scale = [
            Spacing.xxs, Spacing.xs, Spacing.sm, Spacing.md, Spacing.lg, Spacing.xl, Spacing.xxl, Spacing.xxxl,
            Spacing.huge,
        ]

        #expect(scale == [2, 4, 6, 8, 12, 16, 20, 24, 32])
    }

    @Test("Radius matches the spec scale")
    func radius() {
        #expect([Radius.sm, Radius.md, Radius.lg, Radius.xl, Radius.xxl] == [4, 6, 8, 12, 16])
    }

    @Test("Full radius is larger than any component, so shapes clamp to a capsule")
    func fullRadius() {
        #expect(Radius.full >= 500)
        #expect(Radius.full.isFinite)
    }

    @Test("At rest, the glow is the accent at 25% with a 16 pt radius", arguments: ThemeID.allCases)
    func glowAtRest(theme: ThemeID) {
        let chronoTheme = ChronoTheme.theme(for: theme)
        let accent = chronoTheme.colors.rgba.accentPrimary

        let glow = Elevation.glow(theme: chronoTheme, intensity: 0)

        #expect(glow.color == RGBA(red: accent.red, green: accent.green, blue: accent.blue, alpha: 0.25))
        #expect(glow.radius == 16)
    }

    @Test("At full pulse, the glow is the accent at 55% with a 28 pt radius")
    func glowAtPeak() {
        let glow = Elevation.glow(theme: .obsidian, intensity: 1)

        #expect(abs(glow.color.alpha - 0.55) < 0.0001)
        #expect(glow.radius == 28)
    }

    @Test("Glow intensity interpolates and is clamped to 0...1")
    func glowIntensityClamps() {
        let half = Elevation.glow(theme: .obsidian, intensity: 0.5)

        #expect(abs(half.color.alpha - 0.40) < 0.0001)
        #expect(half.radius == 22)
        #expect(Elevation.glow(theme: .obsidian, intensity: -1) == Elevation.glow(theme: .obsidian, intensity: 0))
        #expect(Elevation.glow(theme: .obsidian, intensity: 3) == Elevation.glow(theme: .obsidian, intensity: 1))
    }

    @Test("The opacity scale matches the spec")
    func opacityScale() {
        let scale = [
            Opacity.disabled, Opacity.hover, Opacity.tintFill, Opacity.tintBorder, Opacity.glowRest, Opacity.glowPeak,
            Opacity.pulseDotMinimum, Opacity.keycapHighlight, Opacity.chartMuted,
        ]

        #expect(scale == [0.4, 0.6, 0.2, 0.35, 0.25, 0.55, 0.4, 0.1, 0.45])
    }

    @Test("No component sets a literal opacity: they all read the Opacity scale")
    func componentsUseTheOpacityScale() throws {
        let components = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Sources/ChronoDesign/Components")
        let files = try FileManager.default.contentsOfDirectory(at: components, includingPropertiesForKeys: nil)
        let literal = /\.opacity\([^)]*\d\.\d/

        #expect(files.count > 10)
        for file in files where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            #expect(source.firstMatch(of: literal) == nil, "\(file.lastPathComponent)")
        }
    }

    @Test("No shadow is fully transparent with no blur")
    func noShadow() {
        #expect(Elevation.none.color.alpha == 0)
        #expect(Elevation.none.radius == 0)
    }

    @Test("The popover shadow is black at 50% with a 24 pt radius")
    func popoverShadow() {
        #expect(Elevation.popover.color == RGBA(red: 0, green: 0, blue: 0, alpha: 0.5))
        #expect(Elevation.popover.radius == 24)
    }
}
