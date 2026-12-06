import AppKit
import ChronoCore
import ChronoDesign
import SwiftUI
import Testing

@testable import ChronoFeatures

/// Draws Backup & Export off-screen in both themes (spec data-portability "Testing": rendering).
@MainActor
@Suite("Backup & Export rendering", .serialized, .timeLimit(.minutes(2)))
struct PortabilityRenderingTests {
    private static let size = CGSize(width: 1_056, height: 900)
    private static let narrow = CGSize(width: 700, height: 1_700)

    private func draw(_ model: PortabilityViewModel, named name: String, theme: ThemeID, size: CGSize = size) throws {
        let view = PortabilityScreen(model: model, reveal: {})
            .chronoTheme(.theme(for: theme)).frame(width: size.width, height: size.height)
        #expect(Offscreen.draw(view) == size)
        try Offscreen.writeGalleryPNG(view, named: "portability-\(name)-\(theme.rawValue)", size: size)
    }

    private var history: [Snapshot] {
        [
            (SnapshotKind.daily, december(7, 9)), (.manual, december(6, 18, 42)), (.daily, december(5, 9)),
            (.restore, december(1, 9)),
        ].map {
            Snapshot(name: SnapshotName.make(kind: $0, at: $1), date: $1, kind: $0, byteCount: 4_200_000)
        }
    }

    @Test("With a history, in both themes and narrow", arguments: ThemeID.allCases)
    func withHistory(theme: ThemeID) async throws {
        let harness = PortabilityHarness(snapshots: history)
        await harness.model.load()
        try draw(harness.model, named: "history", theme: theme)
        try draw(harness.model, named: "narrow", theme: theme, size: Self.narrow)
    }

    @Test("Empty, with SQLite chosen", arguments: ThemeID.allCases)
    func empty(theme: ThemeID) async throws {
        let harness = PortabilityHarness()
        await harness.model.load()
        harness.model.options.format = .sqlite
        try draw(harness.model, named: "empty", theme: theme)
    }

    @Test("A failure and a restore notice", arguments: ThemeID.allCases)
    func messages(theme: ThemeID) async throws {
        let harness = PortabilityHarness(notice: .restored, failures: .init(create: true))
        await harness.model.load()
        await harness.model.runBackupNow()
        try draw(harness.model, named: "messages", theme: theme)
    }
}
