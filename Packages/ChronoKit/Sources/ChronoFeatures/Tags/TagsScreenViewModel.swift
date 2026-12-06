import ChronoCore
import Foundation
import Observation

/// The Projects & Tags screen (spec tags "Screens").
@MainActor
@Observable
public final class TagsScreenViewModel {
    public private(set) var tiles = TagsTiles()
    /// The header's "5 Active Buckets", whatever the filter.
    public private(set) var activeCount = 0
    /// Whether the first snapshot has arrived.
    public private(set) var isLoaded = false
    /// Set when the tags or totals can't be read.
    public private(set) var failureMessage: String?
    /// The card the sidebar asked to bring into view.
    public private(set) var focusedTagID: Tag.ID?
    /// The first tag of the running session, whose Start button reads "Recording" (spec tags D8).
    public private(set) var recordingTagID: Tag.ID?

    /// The open create/edit sheet, if any.
    public var editor: TagEditorViewModel?
    /// The delete waiting for confirmation, if any.
    public var pendingDeletion: TagDeletion?
    /// A failed action, shown as an alert.
    public var actionMessage: String?
    /// "Filter tags…" (spec tags D13).
    public var query = ""
    public var showsArchived = false
    public var viewMode: TagsViewMode {
        didSet { defaults.set(viewMode.rawValue, forKey: TagsDefaultsKey.viewMode) }
    }

    private let feed: TagsFeed
    private let actions: TagsCatalogActions
    private let sessions: any ActiveSessionStore
    private let defaults: UserDefaults
    /// The colours the create/edit sheet offers (spec tags D11), from design-system's `TagPalette`.
    private let presets: [String]
    /// Every tag, archived ones included, in order.
    private var allCards: [TagCardModel] = []
    /// Loading the tags for the sheet; the latest request wins.
    private var presentation: Task<Void, Never>?

    /// What the screen reads and drives: the app's stores and timer, or fakes in tests.
    public struct Context {
        public let stores: Stores
        public let timer: TimerService
        public let days: any DayChangeSource
        public let time: any TimeSource
        public let calendar: Calendar

        public init(
            stores: Stores, timer: TimerService, days: any DayChangeSource, time: any TimeSource, calendar: Calendar
        ) {
            (self.stores, self.timer, self.days, self.time, self.calendar) = (stores, timer, days, time, calendar)
        }
    }

    /// Built by the composition root, which passes design-system's tag palette as `presets`.
    public init(context: Context, presets: [String], defaults: UserDefaults = .standard) {
        let stores = context.stores
        feed = TagsFeed(stores: stores, days: context.days, time: context.time, calendar: context.calendar)
        actions = TagsCatalogActions(tags: stores.tags, timer: context.timer, settings: stores.settings)
        sessions = stores.activeSession
        self.presets = presets
        self.defaults = defaults
        viewMode = defaults.string(forKey: TagsDefaultsKey.viewMode).flatMap(TagsViewMode.init) ?? .grid
    }

    // MARK: What is shown

    /// The cards the filter and "Show Archived" let through.
    public var cards: [TagCardModel] {
        allCards.filter { (showsArchived || !$0.tag.isArchived) && TagFilter.matches($0.tag, query: query) }
    }

    /// No tags at all, archived ones included: the screen shows its first-run state.
    public var isEmpty: Bool { isLoaded && allCards.isEmpty }

    /// A filter that hides every tag.
    public var hasNoMatch: Bool { isLoaded && !allCards.isEmpty && isFiltering && cards.isEmpty }

    private var isFiltering: Bool { !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var allTags: [Tag] { allCards.map(\.tag) }

    public func clearFilter() { query = "" }

    // MARK: Following the stores

    /// Follows the stores until cancelled; called from the view's `.task`.
    public func run() async {
        async let session: Void = followSession()
        await feed.run(
            update: { [weak self] in self?.apply($0) },
            fail: { [weak self] in self?.loadFailed($0) })
        await session
    }

    private func followSession() async {
        do {
            for try await session in sessions.observe() {
                recordingTagID = session.flatMap { $0.isRunning ? $0.tagIDs.first : nil }
            }
        } catch is CancellationError {
            return
        } catch {
            loadFailed(error)
        }
    }

    private func loadFailed(_ error: any Error) {
        failureMessage = TagsStrings.loadFailed(ErrorStrings.reason(error))
        LogCategory.tags.logger.error("Tags screen failed: \(String(describing: error), privacy: .private)")
    }

    private func apply(_ snapshot: TagsSnapshot) {
        allCards = TagCardModel.cards(of: snapshot)
        let active = snapshot.activeTags
        tiles = TagsTiles(
            weeklyTargetCap: active.compactMap(\.weeklyTarget).reduce(.zero, +), thisWeek: snapshot.week.overall,
            allTime: snapshot.allTime.overall)
        activeCount = active.count
        failureMessage = nil
        isLoaded = true
    }

    // MARK: Sheet and focus

    /// Opens the create sheet: the Create Tag pill, the ghost card, ⌘T and the sidebar `+`.
    public func presentCreate() {
        present { _ in .create }
    }

    /// Opens the sheet on the tag with `id`.
    public func presentEdit(_ id: Tag.ID) {
        present { tags in tags.first { $0.id == id }.map(TagEditorViewModel.Mode.edit) }
    }

    /// Reads the tags first: the sheet can be asked for before the screen has ever loaded, and its default colour,
    /// suggestions and duplicate messages need them all.
    private func present(_ mode: @escaping @MainActor ([Tag]) -> TagEditorViewModel.Mode?) {
        presentation?.cancel()
        presentation = Task { [weak self, store = actions.tags, presets] in
            do {
                let tags = try await store.tags(includeArchived: true)
                guard !Task.isCancelled, let mode = mode(tags) else { return }
                self?.editor = TagEditorViewModel(mode: mode, existing: tags, store: store, presets: presets)
            } catch {
                self?.report(error)
            }
        }
    }

    /// Brings the tag's card into view, clearing whatever would hide it: the filter and, for an archived tag, the
    /// "Show Archived" switch (spec tags D14, command-palette D6).
    public func focus(_ id: Tag.ID) {
        query = ""
        if allCards.first(where: { $0.tag.id == id })?.tag.isArchived == true { showsArchived = true }
        focusedTagID = id
    }

    // MARK: Archive and delete

    public func setArchived(_ isArchived: Bool, id: Tag.ID) async {
        // The sidebar can ask before the screen has loaded, so fall back to the store.
        var tag = allTags.first { $0.id == id }
        if tag == nil { tag = await storedTag(id) }
        guard let tag else { return }
        await perform { try await $0.setArchived(isArchived, tag: tag) }
    }

    /// Asks before deleting (spec tags D6).
    public func requestDelete(_ id: Tag.ID) {
        guard let card = allCards.first(where: { $0.id == id }) else { return }
        pendingDeletion = TagDeletion(tag: card.tag, entryCount: card.entryCount)
    }

    public func confirmDelete(_ deletion: TagDeletion) async {
        pendingDeletion = nil
        await perform { try await $0.delete(deletion.id, entryCount: deletion.entryCount) }
    }

    private func storedTag(_ id: Tag.ID) async -> Tag? {
        do {
            return try await actions.tags.tags(includeArchived: true).first { $0.id == id }
        } catch {
            report(error)
            return nil
        }
    }

    // MARK: Reorder

    /// Whether Move Up (−1) or Move Down (+1) can act: never while filtering, which hides the neighbours.
    public func canMove(_ id: Tag.ID, by offset: Int) -> Bool {
        !isFiltering && TagOrder.neighbor(of: id, by: offset, in: allTags) != nil
    }

    public func move(_ id: Tag.ID, by offset: Int) async {
        guard canMove(id, by: offset), let target = TagOrder.neighbor(of: id, by: offset, in: allTags) else { return }
        await move(id, onto: target)
    }

    /// `id` takes `target`'s place (drag and drop, spec tags D9).
    public func move(_ id: Tag.ID, onto target: Tag.ID) async {
        guard !isFiltering, let order = TagOrder.moving(id, onto: target, in: allTags) else { return }
        await perform { try await $0.reorder(order) }
    }

    // MARK: Start

    public func start(_ id: Tag.ID) async {
        guard recordingTagID != id else { return }
        await perform { try await $0.start(id) }
    }

    private func perform(_ action: @Sendable (TagsCatalogActions) async throws -> Void) async {
        do {
            try await action(actions)
        } catch {
            report(error)
        }
    }

    private func report(_ error: any Error) {
        actionMessage = TagsStrings.actionFailed(ErrorStrings.reason(error))
        LogCategory.tags.logger.error("Tag action failed: \(String(describing: error), privacy: .private)")
    }
}
