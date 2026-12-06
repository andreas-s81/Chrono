import ChronoCore
import ChronoDesign
import SwiftUI

/// The command palette over the sample day (NFR AR10), in both themes.
private struct PalettePreview: View {
    @State private var model: CommandPaletteViewModel
    private let stores = InMemoryStores()
    private let theme: ChronoTheme
    private let query: String

    init(theme: ChronoTheme, query: String) {
        self.theme = theme
        self.query = query
        _model = State(
            initialValue: CommandPaletteViewModel(
                stores: stores.stores, canPresent: { true },
                actions: .init(go: { _ in }, show: { _ in }, open: { _ in })
            ))
    }

    var body: some View {
        CommandPaletteSheet(model: model)
            .chronoTheme(theme)
            .task {
                // Best-effort: a preview with no sample data still draws the screens.
                try? await PreviewFixtures.SampleDay().load(into: stores.stores)
                await model.load()
                model.query = query
            }
    }
}

#Preview("Defaults · Obsidian") { PalettePreview(theme: .obsidian, query: "") }
#Preview("Defaults · Tokyo Night") { PalettePreview(theme: .tokyoNight, query: "") }
#Preview("Query · Obsidian") { PalettePreview(theme: .obsidian, query: "tele") }
#Preview("No match · Tokyo Night") { PalettePreview(theme: .tokyoNight, query: "zzzz") }
