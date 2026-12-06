import AppKit
import ChronoCore
import ChronoDesign
import SwiftUI
import Testing

@testable import ChronoFeatures

/// Draws the analytics screen off-screen in both themes and every range (spec analytics "Testing": rendering).
@MainActor
@Suite("Analytics rendering", .serialized, .timeLimit(.minutes(2)))
struct AnalyticsRenderingTests {
    private static let size = CGSize(width: 1_056, height: 900)
    private static let narrow = CGSize(width: 700, height: 1_500)
    private static let patience = Duration.seconds(30)

    private func draw(_ model: AnalyticsViewModel, named name: String, theme: ThemeID, size: CGSize = size) throws {
        let view = AnalyticsScreen(model: model, copyToPasteboard: { _ in })
            .chronoTheme(.theme(for: theme)).frame(width: size.width, height: size.height)
        #expect(Offscreen.draw(view) == size)
        try Offscreen.writeGalleryPNG(view, named: "analytics-\(name)-\(theme.rawValue)", size: size)
    }

    /// The sample history in the harness's stores, with the clock at the sample day's end.
    private func filled(_ harness: AnalyticsHarness, session: Bool = false) async throws -> PreviewFixtures.History {
        let history = PreviewFixtures.History(calendar: scheduleCalendar)
        harness.time.now = history.now
        let running = PreviewFixtures.SampleDay(calendar: scheduleCalendar).session
        try await history.load(into: harness.stores, session: session ? running : nil)
        return history
    }

    @Test("Every range draws with data, in both themes", arguments: ThemeID.allCases)
    func ranges(theme: ThemeID) async throws {
        let harness = try await AnalyticsHarness(insertTag: false)
        _ = try await filled(harness, session: true)
        let following = harness.following()
        defer { following.cancel() }
        await eventually(within: Self.patience) { harness.model.isLoaded }

        for range in AnalyticsRange.allCases {
            harness.model.show(range)
            following.cancel()
            let again = harness.following()
            await eventually(within: Self.patience) {
                harness.model.report(at: harness.time.now)?.period.range == range
            }
            try draw(harness.model, named: range.rawValue, theme: theme)
            again.cancel()
        }
        try draw(harness.model, named: "narrow", theme: theme, size: Self.narrow)
    }

    @Test("A source that fails shows its message over the header", arguments: ThemeID.allCases)
    func failure(theme: ThemeID) async throws {
        let harness = try await AnalyticsHarness(stores: InMemoryStores().withFailingTags, insertTag: false)
        let following = harness.following()
        defer { following.cancel() }
        await eventually(within: Self.patience) { harness.model.failure != nil }
        try draw(harness.model, named: "failed", theme: theme)
    }

    @Test("A range with nothing tracked draws its empty state", arguments: ThemeID.allCases)
    func empty(theme: ThemeID) async throws {
        let harness = try await AnalyticsHarness(insertTag: false)
        harness.time.now = PreviewFixtures.SampleDay(calendar: scheduleCalendar).now
        let following = harness.following()
        defer { following.cancel() }
        await eventually(within: Self.patience) { harness.model.isLoaded }
        try draw(harness.model, named: "empty", theme: theme)
    }
}
