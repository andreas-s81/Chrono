import ChronoCore
import ChronoDesign
import SwiftUI

/// The Projects & Tags screen (spec tags "Screens"): header, summary tiles and the tags as cards or as a table.
public struct TagsScreen: View {
    @Environment(\.chronoTheme) private var theme
    @Bindable private var model: TagsScreenViewModel
    private let title: String
    private let createKeycap: String?

    /// `title` is the route's screen title and `createKeycap` the New Tag shortcut (`⌘T`), passed in by the
    /// composition root so the screen and the shell agree.
    public init(model: TagsScreenViewModel, title: String, createKeycap: String? = nil) {
        self.model = model
        self.title = title
        self.createKeycap = createKeycap
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                content
                    .padding(Spacing.huge)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onChange(of: model.focusedTagID, initial: true) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
        .background(theme.colors.surfaceBase)
        .task { await model.run() }
        .sheet(item: $model.editor) { TagEditorSheet(model: $0) }
        .modifier(TagsDialogs(model: model))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Spacing.xxxl) {
            TagsHeader(title: title, model: model, createKeycap: createKeycap)
            if let message = model.failureMessage {
                Text(message)
                    .chronoFont(.body)
                    .foregroundStyle(theme.colors.statusDanger)
            }
            TagsSummaryTiles(tiles: model.tiles)
            tags
        }
    }

    @ViewBuilder private var tags: some View {
        if model.isEmpty {
            EmptyState(symbol: TagsSymbol.tag, title: TagsStrings.emptyTitle, message: TagsStrings.emptyMessage)
                .frame(maxWidth: .infinity)
        }
        if model.hasNoMatch {
            VStack(spacing: Spacing.md) {
                EmptyState(symbol: TagsSymbol.tag, title: TagsStrings.noMatch(model.query), message: "")
                Button(TagsStrings.clearFilter) { model.clearFilter() }
                    .buttonStyle(ChronoButtonStyle(.secondary))
                    .accessibilityIdentifier(TagsAccessibilityID.clearFilter)
            }
            .frame(maxWidth: .infinity)
        } else if model.viewMode == .table && !model.isEmpty {
            TagsTable(model: model)
        } else {
            TagsGrid(model: model)
        }
    }
}

/// The delete confirmation (spec tags D6) and the alert for a failed action.
private struct TagsDialogs: ViewModifier {
    @Bindable var model: TagsScreenViewModel

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                TagsStrings.deleteTitle(model.pendingDeletion?.tag.name ?? ""), isPresented: isDeleting,
                presenting: model.pendingDeletion
            ) { deletion in
                Button(TagsStrings.deleteTag, role: .destructive) {
                    Task { await model.confirmDelete(deletion) }
                }
            } message: { deletion in
                Text(TagsStrings.deleteMessage(deletion.entryCount))
            }
            .alert(TagsStrings.actionFailedTitle, isPresented: hasFailed, presenting: model.actionMessage) { _ in
            } message: { message in
                Text(message)
            }
    }

    private var isDeleting: Binding<Bool> {
        Binding {
            model.pendingDeletion != nil
        } set: { isShown in
            if !isShown { model.pendingDeletion = nil }
        }
    }

    private var hasFailed: Binding<Bool> {
        Binding {
            model.actionMessage != nil
        } set: { isShown in
            if !isShown { model.actionMessage = nil }
        }
    }
}

/// SF Symbols of the tags module (NFR MN4).
enum TagsSymbol {
    static let tag = "tag"
    static let plus = "plus"
    static let minus = "minus"
    static let more = "ellipsis"
}

#Preview {
    @Previewable @State var model: TagsScreenViewModel?
    let catalog = PreviewFixtures.TagCatalog()
    ThemePreviews {
        if let model { TagsScreen(model: model, title: "Projects & Tags") }
    }
    .frame(width: 1_600, height: 760)
    .task {
        let stores = await PreviewFixtures.tagCatalogStores()
        model = .preview(stores.stores, now: catalog.now)
    }
}

#Preview("Empty") {
    ThemePreviews {
        TagsScreen(model: .preview(InMemoryStores().stores, now: .distantPast), title: "Projects & Tags")
    }
    .frame(width: 1_200, height: 520)
}

extension TagsScreenViewModel {
    /// A model over fakes, for previews.
    static func preview(_ stores: Stores, now: Date) -> TagsScreenViewModel {
        let time = FixedTimeSource(now)
        return TagsScreenViewModel(
            context: .init(
                stores: stores, timer: TimerService(activeSession: stores.activeSession, time: time),
                days: ManualDayChangeSource(), time: time, calendar: .autoupdatingCurrent),
            presets: TagPalette.presets)
    }
}
