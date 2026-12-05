import ChronoDesign
import SwiftUI
import Testing

@MainActor
@Suite("Surface and metric components")
struct SurfaceComponentTests {
    // MARK: ChronoCard

    @Test("Standard cards use radius 12 and hero cards radius 16")
    func cardRadii() {
        #expect(ChronoCard<EmptyView>.Style.standard.radius == Radius.xl)
        #expect(ChronoCard<EmptyView>.Style.hero.radius == Radius.xxl)
        #expect(Radius.xl == 12)
        #expect(Radius.xxl == 16)
    }

    @Test("Hero cards have more padding than standard cards")
    func cardPadding() {
        #expect(ChronoCard<EmptyView>.Style.standard.padding == Spacing.xl)
        #expect(ChronoCard<EmptyView>.Style.hero.padding == Spacing.xxxl)
    }

    // MARK: ChronoProgressBar

    @Test(
        "The progress fraction is clamped to 0...1",
        arguments: [(-0.2, 0.0), (1.4, 1.0), (0.68, 0.68), (0, 0), (1, 1), (.nan, 0), (.infinity, 1), (-.infinity, 0)]
    )
    func progressClamps(fraction: Double, expected: Double) {
        #expect(ChronoProgressBar(fraction: fraction).clampedFraction == expected)
    }

    @Test("The progress bar reads its value as a whole percentage")
    func progressAccessibilityValue() {
        #expect(ChronoProgressBar(fraction: 0.68).accessibilityValueText == "68 percent")
        #expect(ChronoProgressBar(fraction: 0).accessibilityValueText == "0 percent")
        #expect(ChronoProgressBar(fraction: 1.4).accessibilityValueText == "100 percent")
        #expect(ChronoProgressBar(fraction: 0.005).accessibilityValueText == "1 percent")
    }

    @Test("The progress bar has a default accessibility label that callers can replace")
    func progressAccessibilityLabel() {
        #expect(ChronoProgressBar(fraction: 0.5).label == "Progress")
        #expect(ChronoProgressBar(fraction: 0.5, label: "Daily target").label == "Daily target")
    }

    // MARK: SegmentedDashes

    @Test("4 of 5 gives 4 filled segments and 1 empty")
    func dashesFourOfFive() {
        let dashes = SegmentedDashes(filled: 4, total: 5)

        #expect(dashes.segments == [true, true, true, true, false])
        #expect(dashes.accessibilityValueText == "4 of 5")
    }

    @Test("More filled than total is clamped to total")
    func dashesOverfilled() {
        let dashes = SegmentedDashes(filled: 7, total: 5)

        #expect(dashes.segments == [true, true, true, true, true])
        #expect(dashes.accessibilityValueText == "5 of 5")
    }

    @Test("Negative counts are clamped to zero")
    func dashesNegative() {
        #expect(SegmentedDashes(filled: -2, total: 3).segments == [false, false, false])
        #expect(SegmentedDashes(filled: 2, total: -1).segments == [])
        #expect(SegmentedDashes(filled: 2, total: -1).accessibilityValueText == "0 of 0")
    }

    @Test("The dashes have a default accessibility label that callers can replace")
    func dashesAccessibilityLabel() {
        #expect(SegmentedDashes(filled: 1, total: 2).label == "Progress")
        #expect(SegmentedDashes(filled: 1, total: 2, label: "Focus sessions").label == "Focus sessions")
    }

    // MARK: SectionHeader

    @Test(
        "The count reads as entries, singular for one", arguments: [(5, "5 entries"), (1, "1 entry"), (0, "0 entries")])
    func sectionHeaderCount(count: Int, expected: String) {
        #expect(SectionHeader(title: "Today's Timeline Log", count: count).countText == expected)
    }

    @Test("Without a count, the header shows none")
    func sectionHeaderWithoutCount() {
        #expect(SectionHeader(title: "Tags").countText == nil)
    }

    @Test("The header reads title and count together")
    func sectionHeaderAccessibilityLabel() {
        #expect(
            SectionHeader(title: "Today's Timeline Log", count: 5).accessibilityText
                == "Today's Timeline Log, 5 entries")
        #expect(SectionHeader(title: "Tags").accessibilityText == "Tags")
    }

    // MARK: StatTile and EmptyState

    @Test("A stat tile reads its title, value and trailing text together")
    func statTileAccessibilityLabel() {
        let tile = StatTile(title: "Logged Today", value: "05:24", trailing: "/ 8h 00m")

        #expect(tile.accessibilityText == "Logged Today, 05:24 / 8h 00m")
        #expect(StatTile(title: "Focus Sessions", value: "4").accessibilityText == "Focus Sessions, 4")
    }

    @Test("An empty state reads its title and message together")
    func emptyStateAccessibilityLabel() {
        let empty = EmptyState(symbol: "tray", title: "No entries yet", message: "Start a timer to log time.")

        #expect(empty.accessibilityText == "No entries yet. Start a timer to log time.")
    }
}
