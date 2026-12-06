import ChronoCore
import Foundation
import Observation

/// Search over screens, tags and entries, and going to the one chosen (spec command-palette).
///
/// The tags and entries are read once when the palette opens and filtered in memory; the text of each is folded
/// once, so a keystroke only folds the query (D4).
@MainActor
@Observable
public final class CommandPaletteViewModel {
    /// What choosing a result does. Each runs after the palette has finished closing (D6).
    public struct Actions {
        public var go: @MainActor (ShellRoute) -> Void
        public var show: @MainActor (Tag) -> Void
        public var open: @MainActor (TimeEntry) -> Void

        public init(
            go: @escaping @MainActor (ShellRoute) -> Void, show: @escaping @MainActor (Tag) -> Void,
            open: @escaping @MainActor (TimeEntry) -> Void
        ) {
            self.go = go
            self.show = show
            self.open = open
        }
    }

    /// Most results of each kind with a query (D5); the defaults for an empty query are shorter.
    static let tagLimit = 5
    static let entryLimit = 8
    static let defaultEntryLimit = 5

    /// What the sheet is bound to. It is also set to `false` by the sheet itself when it closes.
    public var isPresented = false
    public var query = "" {
        didSet { if query != oldValue { refresh() } }
    }
    public private(set) var sections: [PaletteSection] = []
    public private(set) var highlighted: PaletteItem.ID?
    public private(set) var failure: String?

    private struct Candidate {
        let item: PaletteItem
        let folded: [String]
    }

    private let stores: Stores
    private let canPresent: @MainActor () -> Bool
    private let actions: Actions
    private var tags: [Tag] = []
    private var tagCandidates: [Candidate] = []
    private var entryCandidates: [Candidate] = []
    private var destinationCandidates: [Candidate]
    private var pending: PaletteItem?

    /// - Parameters:
    ///   - destinations: the screens to offer, in order.
    ///   - canPresent: asked before opening; `false` while something else holds the window (D1).
    public init(
        stores: Stores, destinations: [ShellRoute] = ShellRoute.allCases, canPresent: @escaping @MainActor () -> Bool,
        actions: Actions
    ) {
        self.stores = stores
        self.canPresent = canPresent
        self.actions = actions
        destinationCandidates = destinations.map {
            Candidate(
                item: .destination($0), folded: [$0.sidebarTitle, $0.screenTitle].map(SearchTerms.fold))
        }
        refresh()
    }

    /// The items in the order they are listed.
    public var items: [PaletteItem] { sections.flatMap(\.items) }

    /// The tags of `entry`, in the sidebar's order.
    public func tags(of entry: TimeEntry) -> [Tag] {
        tags.filter { entry.tagIDs.contains($0.id) }
    }

    // MARK: Opening and closing

    /// Opens the palette, unless it is open or another sheet, alert or panel holds the window. A choice left over
    /// from a sheet that never reported closing is dropped, never run late.
    @discardableResult
    public func present() -> Bool {
        guard !isPresented, canPresent() else { return false }
        pending = nil
        query = ""
        isPresented = true
        return true
    }

    /// Reads the tags and entries; the sheet calls it each time it appears.
    public func load() async {
        do {
            let loadedTags = try await stores.tags.tags(includeArchived: true)
            let everything = DateInterval(start: .distantPast, end: .distantFuture)
            let loadedEntries = try await stores.entries.entries(overlapping: everything)
            failure = nil
            index(tags: loadedTags, entries: loadedEntries)
        } catch {
            failure = PaletteStrings.loadFailed(ErrorStrings.reason(error))
            index(tags: [], entries: [])
        }
        refresh()
    }

    /// Called when the sheet has finished closing: now it is safe to show what was chosen.
    public func didDismiss() {
        guard let item = pending else { return }
        pending = nil
        switch item {
        case .destination(let route): actions.go(route)
        case .tag(let tag): actions.show(tag)
        case .entry(let entry): actions.open(entry)
        }
    }

    // MARK: Choosing

    public func move(by offset: Int) {
        let ids = items.map(\.id)
        guard !ids.isEmpty else { return }
        let current = highlighted.flatMap(ids.firstIndex(of:)) ?? 0
        highlighted = ids[min(max(current + offset, 0), ids.count - 1)]
    }

    public func chooseHighlighted() {
        guard let item = items.first(where: { $0.id == highlighted }) else { return }
        choose(item)
    }

    /// Closes the palette; the action follows in `didDismiss()`.
    public func choose(_ item: PaletteItem) {
        pending = item
        isPresented = false
    }

    /// Closes without doing anything (Esc).
    public func cancel() {
        pending = nil
        isPresented = false
    }

    // MARK: Searching

    private func index(tags loaded: [Tag], entries: [TimeEntry]) {
        tags = loaded.sorted { ($0.isArchived ? 1 : 0, $0.sortOrder) < ($1.isArchived ? 1 : 0, $1.sortOrder) }
        tagCandidates = tags.map { tag in
            Candidate(
                item: .tag(tag),
                folded: [tag.name, tag.shortCode, tag.summary, tag.kind].compactMap { $0 }.map(SearchTerms.fold))
        }
        let names = Dictionary(uniqueKeysWithValues: tags.map { ($0.id, SearchTerms.fold($0.name)) })
        entryCandidates = entries.sorted { $0.startedAt > $1.startedAt }.map { entry in
            let fields = [entry.title, entry.notes ?? ""] + entry.tagIDs.compactMap { names[$0] }
            return Candidate(item: .entry(entry), folded: fields.map(SearchTerms.fold))
        }
    }

    private func refresh() {
        let terms = SearchTerms(query)
        let entryLimit = terms.isEmpty ? Self.defaultEntryLimit : Self.entryLimit
        let found: [PaletteSection] = [
            PaletteSection(kind: .destinations, items: matching(destinationCandidates, terms, limit: .max)),
            PaletteSection(kind: .tags, items: matching(tagCandidates, terms, limit: Self.tagLimit)),
            PaletteSection(kind: .entries, items: matching(entryCandidates, terms, limit: entryLimit)),
        ]
        sections = found.filter { !$0.items.isEmpty }
        highlighted = sections.first?.items.first?.id
    }

    private func matching(_ candidates: [Candidate], _ terms: SearchTerms, limit: Int) -> [PaletteItem] {
        var result: [PaletteItem] = []
        for candidate in candidates where terms.matches(folded: candidate.folded) {
            result.append(candidate.item)
            if result.count == limit { break }
        }
        return result
    }
}
