import ChronoCore
import Foundation
import Observation

/// The Live Tracker screen: today's log and tiles, the log filter, deleting, and which sheet is open (spec tracker
/// D1–D4, D10–D15). One instance for the app's lifetime, so ⌘N can open the editor from any screen.
@MainActor
@Observable
public final class TrackerViewModel {
    /// Entries overlapping yesterday and today.
    private var entries: [TimeEntry] = []
    public private(set) var target = Duration.zero
    public private(set) var isLoaded = false
    private var chosenFilter: Tag.ID?
    /// The open editor sheet.
    public var editor: EntryEditorViewModel? {
        didSet {
            if editor == nil, let entry = oldValue?.deletionRequested { deletionAfterSheet = entry }
        }
    }
    /// An entry the closing sheet asked to delete; `editorDismissed()` asks for confirmation.
    private var deletionAfterSheet: TimeEntry?
    /// The entry whose deletion waits for a yes.
    public var pendingDeletion: TimeEntry?
    public var isPickingTags = false
    /// Whether another screen has an editor sheet open; the composition root says.
    public var otherEditorIsOpen: () -> Bool = { false }
    public var failure: String?

    public let controls: TimerControlsViewModel

    private let stores: Stores
    private let timer: TimerService
    private let targets: DailyTargetService
    private let days: any DayChangeSource
    private let time: any TimeSource
    let calendar: Calendar

    public init(
        stores: Stores, controls: TimerControlsViewModel, targets: DailyTargetService, days: any DayChangeSource,
        calendar: Calendar
    ) {
        self.stores = stores
        self.controls = controls
        self.targets = targets
        self.days = days
        self.time = controls.time
        self.timer = controls.timer
        self.calendar = calendar
    }

    // MARK: What is shown

    public var now: Date { time.now }

    /// The entry just logged, when it starts on another day than today: today's log can't show it (D1), so the
    /// screen says where it went.
    public var loggedElsewhere: TimeEntry? {
        guard let entry = controls.lastLogged, !calendar.isDate(entry.startedAt, inSameDayAs: now) else { return nil }
        return entry
    }

    public var rows: [LogRow] {
        DayLog.rows(entries: entries, session: controls.session, at: time.now, calendar: calendar)
    }

    public var sections: [LogSection] {
        DayLog.sections(of: rows, filter: filter, calendar: calendar)
    }

    public var stats: DayStats {
        DayStats.make(
            entries: entries, session: controls.session, target: target, at: time.now, calendar: calendar)
    }

    /// The tags used today, in sidebar order: the filter chips.
    public var filterTags: [Tag] {
        let used = Set(rows.flatMap(\.tagIDs))
        return controls.tags.filter { used.contains($0.id) }
    }

    /// The chosen tag; "All" once no row of today carries it any more (D11).
    public var filter: Tag.ID? {
        get { chosenFilter.flatMap { id in rows.contains { $0.tagIDs.contains(id) } ? id : nil } }
        set { chosenFilter = newValue }
    }

    public func tags(of ids: [Tag.ID]) -> [Tag] {
        ids.compactMap { id in controls.tags.first { $0.id == id } }
    }

    // MARK: Following the stores

    /// Follows today until cancelled, moving on at every day change.
    public func run() async {
        let changes = days.dayChanges()
        var iterator = changes.makeAsyncIterator()
        while !Task.isCancelled {
            let today = Task { await follow() }
            let changed: Void? = await iterator.next()
            today.cancel()
            await today.value
            if changed == nil { return }
        }
    }

    private func follow() async {
        let now = time.now
        guard let today = calendar.dateInterval(of: .day, for: now),
            let yesterday = calendar.date(byAdding: .day, value: -1, to: today.start)
        else { return }
        let key = DayKey(now, calendar: calendar)
        let entryValues = stores.entries.observeEntries(overlapping: DateInterval(start: yesterday, end: today.end))
        let targetValues = targets.observeTargets(in: key...key)
        async let first: Void = forward(entryValues) {
            $0.entries = $1
            $0.isLoaded = true
        }
        async let second: Void = forward(targetValues) { $0.target = $1[key] ?? .zero }
        _ = await (first, second)
    }

    private func forward<Value: Sendable>(
        _ values: AsyncThrowingStream<Value, any Error>, apply: @MainActor (TrackerViewModel, Value) -> Void
    ) async {
        do {
            for try await value in values { apply(self, value) }
        } catch {
            failure = TrackerStrings.loadFailed(ErrorStrings.reason(error))
            LogCategory.tracker.logger.error("Tracker: \(String(describing: error), privacy: .private)")
        }
    }

    // MARK: Actions

    /// Whether any editor sheet is open, here or elsewhere: app commands that would interrupt it do nothing.
    public var isEditorOpen: Bool { editor != nil || otherEditorIsOpen() }

    /// Does nothing while a sheet is open, so ⌘N can't throw away what was typed.
    public func presentNewEntry() {
        guard !isEditorOpen else { return }
        editor = makeEditor(.newEntry)
    }

    public func presentTagPicker() {
        guard !isEditorOpen else { return }
        isPickingTags = true
    }

    public func edit(_ row: LogRow) {
        switch row {
        case .entry(let entry): editor = makeEditor(.entry(entry))
        case .session(let session): editor = makeEditor(.session(session))
        }
    }

    private func makeEditor(_ mode: EntryEditorViewModel.Mode) -> EntryEditorViewModel {
        EntryEditorViewModel(
            mode: mode,
            context: .init(stores: stores, timer: timer, time: time, calendar: calendar, session: controls.session))
    }

    public func requestDelete(_ entry: TimeEntry) {
        pendingDeletion = entry
    }

    /// The sheet has gone: a delete asked for inside it is confirmed now.
    public func editorDismissed() {
        guard let entry = deletionAfterSheet else { return }
        deletionAfterSheet = nil
        requestDelete(entry)
    }

    public func delete(_ entry: TimeEntry) async {
        pendingDeletion = nil
        do {
            try await stores.entries.delete(id: entry.id)
        } catch {
            failure = TrackerStrings.deleteFailed(ErrorStrings.reason(error))
            LogCategory.tracker.logger.error("Delete failed: \(String(describing: error), privacy: .private)")
        }
    }
}
