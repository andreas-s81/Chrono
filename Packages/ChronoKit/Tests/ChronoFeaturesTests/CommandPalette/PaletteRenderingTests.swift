import ChronoCore
import ChronoDesign
import SwiftUI
import Testing

@testable import ChronoFeatures

/// The palette drawn off-screen in both themes (NFR QA5); set `CHRONO_GALLERY_DIR` to keep the pictures.
@MainActor
@Suite("Palette rendering")
struct PaletteRenderingTests {
    private static let size = CGSize(width: 520, height: 440)

    private func draw(_ model: CommandPaletteViewModel, named name: String, theme: ThemeID) throws {
        let view = CommandPaletteSheet(model: model).chronoTheme(.theme(for: theme))
            .frame(width: Self.size.width, height: Self.size.height)
        #expect(Offscreen.draw(view) == Self.size)
        try Offscreen.writeGalleryPNG(view, named: "palette-\(name)-\(theme.rawValue)", size: Self.size)
    }

    private func loadedModel(failing: Bool = false) async throws -> CommandPaletteViewModel {
        let memory = InMemoryStores()
        try await PreviewFixtures.SampleDay().load(into: memory.stores)
        let model = CommandPaletteViewModel(
            stores: failing ? memory.withFailingTags : memory.stores, canPresent: { true },
            actions: .init(go: { _ in }, show: { _ in }, open: { _ in }))
        await model.load()
        return model
    }

    @Test("Defaults, a query, no match and a failed load", arguments: ThemeID.allCases)
    func states(theme: ThemeID) async throws {
        let model = try await loadedModel()
        try draw(model, named: "defaults", theme: theme)
        model.query = "tele"
        try draw(model, named: "query", theme: theme)
        model.query = "zzzz"
        try draw(model, named: "none", theme: theme)
        try draw(try await loadedModel(failing: true), named: "failed", theme: theme)
    }
}
