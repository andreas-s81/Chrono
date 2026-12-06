import ChronoDesign
import Testing

@Suite("HeatmapScale (spec analytics D10, NFR QA6)")
struct HeatmapScaleTests {
    @Test(
        "Neighbouring steps are at least 1.3:1 apart, and every step differs from the card", arguments: ThemeID.allCases
    )
    func steps(theme: ThemeID) {
        let theme = ChronoTheme.theme(for: theme)
        let fills = (0..<HeatmapScale.stepCount).map { HeatmapScale.fill(step: $0, in: theme) }
        for index in fills.indices.dropLast() {
            let ratio = Contrast.ratio(fills[index], fills[index + 1])
            #expect(ratio >= 1.3, "\(theme.id) step \(index) to \(index + 1): \(ratio)")
        }
        for step in 1..<HeatmapScale.stepCount {
            #expect(Contrast.ratio(fills[step], theme.colors.rgba.surfaceContainer) >= 1.3, "\(theme.id) \(step)")
        }
    }

    @Test("The strongest step is the accent itself, and steps outside the scale clamp")
    func ends() {
        let theme = ChronoTheme.theme(for: .obsidian)
        #expect(HeatmapScale.fill(step: HeatmapScale.stepCount - 1, in: theme) == theme.colors.rgba.accentPrimary)
        #expect(HeatmapScale.fill(step: 99, in: theme) == theme.colors.rgba.accentPrimary)
        #expect(HeatmapScale.fill(step: -1, in: theme) == theme.colors.rgba.surfaceLow)
    }
}
