import ChronoCore
import ChronoDesign
import SwiftUI
import Testing

@testable import ChronoFeatures

/// Draws the tags views off-screen in both themes, with the design's sample tags, to prove they build and lay out
/// (spec tags "Testing": rendering).
@MainActor
@Suite("Tags rendering", .timeLimit(.minutes(1)))
struct TagsRenderingTests {
    private static let size = CGSize(width: 1_280, height: 820)

    private func loadedScreen(
        _ stores: InMemoryStores, now: Date, defaults: UserDefaults = .standard
    ) async -> TagsScreenViewModel {
        let time = FixedTimeSource(now)
        let model = TagsScreenViewModel(
            context: .init(
                stores: stores.stores, timer: TimerService(activeSession: stores.activeSession, time: time),
                days: ManualDayChangeSource(), time: time, calendar: testCalendar),
            presets: TagPalette.presets, defaults: defaults)
        let task = Task { await model.run() }
        await eventually { model.isLoaded }
        task.cancel()
        return model
    }

    @Test("The screen draws with the sample tags in both themes", arguments: ThemeID.allCases)
    func screenDraws(theme: ThemeID) async throws {
        let catalog = PreviewFixtures.TagCatalog(calendar: testCalendar)
        let stores = InMemoryStores()
        try await catalog.load(into: stores.stores)
        let model = await loadedScreen(stores, now: catalog.now)
        #expect(model.cards.count == 5)

        let view = TagsScreen(model: model, title: "Projects & Tags")
            .chronoTheme(.theme(for: theme)).frame(width: 1_280, height: 820)
        #expect(Offscreen.draw(view) == CGSize(width: 1_280, height: 820))
        try Offscreen.writeGalleryPNG(view, named: "tags-\(theme.rawValue)", size: Self.size)
    }

    @Test("The table, an archived tag and a filter with no match draw in both themes", arguments: ThemeID.allCases)
    func tableAndFilterDraw(theme: ThemeID) async throws {
        let catalog = PreviewFixtures.TagCatalog(calendar: testCalendar)
        let stores = InMemoryStores()
        try await catalog.load(into: stores.stores)
        var archived = catalog.tags[1]
        archived.isArchived = true
        try await stores.tags.update(archived)
        let scratch = try ScratchDefaults()
        let model = await loadedScreen(stores, now: catalog.now, defaults: scratch.defaults)
        model.showsArchived = true
        let view = TagsScreen(model: model, title: "Projects & Tags")
            .chronoTheme(.theme(for: theme)).frame(width: 1_280, height: 820)

        try Offscreen.writeGalleryPNG(view, named: "tags-archived-\(theme.rawValue)", size: Self.size)
        #expect(Offscreen.draw(view) == Self.size)
        model.viewMode = .table
        #expect(Offscreen.draw(view) == Self.size)
        try Offscreen.writeGalleryPNG(view, named: "tags-table-\(theme.rawValue)", size: Self.size)
        model.query = "nothing matches this"
        #expect(model.hasNoMatch)
        #expect(Offscreen.draw(view) == Self.size)
        try Offscreen.writeGalleryPNG(view, named: "tags-nomatch-\(theme.rawValue)", size: Self.size)
    }

    @Test("The sidebar list draws in both themes", arguments: ThemeID.allCases)
    func sidebarDraws(theme: ThemeID) async throws {
        let catalog = PreviewFixtures.TagCatalog(calendar: testCalendar)
        let stores = InMemoryStores()
        try await catalog.load(into: stores.stores)
        let model = TagsSidebarViewModel(
            stores: stores.stores, days: ManualDayChangeSource(), time: FixedTimeSource(catalog.now),
            calendar: testCalendar)
        let task = Task { await model.run() }
        defer { task.cancel() }
        await eventually { model.rows.count == 5 }

        let actions = TagsSidebarActions(select: { _ in }, start: { _ in }, edit: { _ in }, archive: { _ in })
        let view = TagsSidebarList(model: model, actions: actions)
            .chronoTheme(.theme(for: theme)).frame(width: 224)
        #expect(Offscreen.draw(view).width == 224)
        try Offscreen.writeGalleryPNG(view, named: "tags-sidebar-\(theme.rawValue)")
    }

    @Test("The empty screen draws in both themes", arguments: ThemeID.allCases)
    func emptyScreenDraws(theme: ThemeID) async throws {
        let model = await loadedScreen(InMemoryStores(), now: saturday)
        #expect(model.isEmpty)

        let view = TagsScreen(model: model, title: "Projects & Tags")
            .chronoTheme(.theme(for: theme)).frame(width: 1_280, height: 820)
        #expect(Offscreen.draw(view) == CGSize(width: 1_280, height: 820))
        try Offscreen.writeGalleryPNG(view, named: "tags-empty-\(theme.rawValue)", size: Self.size)
    }

    @Test("The sheet draws in create and edit mode, with field errors, in both themes", arguments: ThemeID.allCases)
    func sheetDraws(theme: ThemeID) throws {
        let catalog = PreviewFixtures.TagCatalog(calendar: testCalendar)
        let create = TagEditorViewModel(
            mode: .create, existing: catalog.tags, store: InMemoryStores().tags, presets: TagPalette.presets)
        let edit = TagEditorViewModel(
            mode: .edit(catalog.tags[0]), existing: catalog.tags, store: InMemoryStores().tags,
            presets: TagPalette.presets)
        edit.setName("deep work!")
        edit.setShortCode("1X")
        for (name, model) in [("create", create), ("edit", edit)] {
            let view = TagEditorSheet(model: model).chronoTheme(.theme(for: theme))
            let size = Offscreen.draw(view)
            #expect(size.width == 520, "\(name)")
            try Offscreen.writeGalleryPNG(view, named: "tags-sheet-\(name)-\(theme.rawValue)", size: size)
        }
    }
}
