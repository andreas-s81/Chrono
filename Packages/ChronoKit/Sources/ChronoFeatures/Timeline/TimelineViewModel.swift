import ChronoCore
import Foundation
import Observation

/// One column of the day and week grid: a day, or weekend days folded into a narrow strip (spec timeline D5).
public enum TimelineColumn: Equatable, Identifiable {
    case day(DayKey, [TimelineBlock])
    case folded([DayKey])

    public var blocks: [TimelineBlock] {
        if case .day(_, let blocks) = self { blocks } else { [] }
    }

    public var id: DayKey? {
        switch self {
        case .day(let day, _): day
        case .folded(let days): days.first
        }
    }
}

/// A tag in the legend with its time over the days shown (D14).
public struct LegendItem: Equatable, Identifiable {
    public let tag: ChronoCore.Tag
    public let duration: Duration

    public var id: ChronoCore.Tag.ID { tag.id }
}

/// A part of the week's progress bar: a tag's, or the untagged time's.
public struct BarSegment: Equatable, Identifiable {
    public let tag: ChronoCore.Tag?
    /// Of the bar's whole width.
    public let width: Double

    public var id: ChronoCore.Tag.ID? { tag?.id }
}

/// The Timeline screen: what is shown and selected, and the data behind it. Editing is in
/// `TimelineEditingViewModel.swift`. One instance for the app's lifetime (spec timeline).
@MainActor
@Observable
public final class TimelineViewModel {
    public private(set) var scope = TimelineScope.week
    /// `nil` stands for today, so a window left open follows midnight.
    private var chosenDay: DayKey?
    /// The block the inspector shows.
    public var selection: LogRow.ID?
    private var chosenFilter: ChronoCore.Tag.ID?
    /// Minutes per grid slot (D4).
    public var zoomStep: Int {
        didSet { defaults.set(zoomStep, forKey: TimelineDefaultsKey.zoom) }
    }
    public var isWeekendOpened = false

    var entries: [TimeEntry] = []
    var targets: [DayKey: Duration] = [:]
    var overrides: [DayKey: Duration] = [:]
    /// Day targets just set here, shown until the store says the same, so an older notification can't undo a click.
    var pinned: [DayKey: Duration] = [:]
    var coreStart = ScheduleDefaults.settings.coreWindow.start
    public private(set) var isLoaded = false

    /// The open editor sheet.
    public var editor: EntryEditorViewModel?
    /// The entry whose deletion waits for a yes.
    public var pendingDeletion: TimeEntry?
    public var failure: String?

    public let controls: TimerControlsViewModel

    let stores: Stores
    let timer: TimerService
    let time: any TimeSource
    let calendar: Calendar
    private let targetService: DailyTargetService
    private let defaults: UserDefaults

    public init(
        stores: Stores, controls: TimerControlsViewModel, targets: DailyTargetService, calendar: Calendar,
        defaults: UserDefaults
    ) {
        self.stores = stores
        self.controls = controls
        self.targetService = targets
        self.calendar = calendar
        self.defaults = defaults
        time = controls.time
        timer = controls.timer
        let saved = defaults.integer(forKey: TimelineDefaultsKey.zoom)
        zoomStep = TimelineLimits.zoomSteps.contains(saved) ? saved : TimelineLimits.defaultZoomStep
    }

    // MARK: Days

    public var now: Date { time.now }
    public var today: DayKey { DayKey(time.now, calendar: calendar) }
    public var selectedDay: DayKey { chosenDay ?? today }
    public var days: [DayKey] { TimelineSpan.days(scope, around: selectedDay, calendar: calendar) }
    public var weekDays: [DayKey] { TimelineSpan.days(.week, around: selectedDay, calendar: calendar) }

    /// The days whose data is needed: those shown, the selected week and the week before it.
    public var range: ClosedRange<DayKey> {
        let week = weekDays
        let before = week.compactMap { $0.adding(days: -week.count) }
        let all = days + week + before
        return (all.min() ?? selectedDay)...(all.max() ?? selectedDay)
    }

    // MARK: Navigation

    public func show(_ scope: TimelineScope) {
        self.scope = scope
        selection = nil
    }

    public func move(by count: Int) {
        let day = TimelineSpan.moved(selectedDay, by: count, scope: scope, calendar: calendar)
        chosenDay = day == today ? nil : day
        selection = nil
    }

    public func goToToday() {
        select(day: today)
    }

    public func select(day: DayKey) {
        if !weekDays.contains(day) || scope == .day { selection = nil }
        chosenDay = day == today ? nil : day
    }

    /// A month day opens in Day view (D19).
    public func open(day: DayKey) {
        select(day: day)
        show(.day)
    }

    // MARK: What is shown

    public var rows: [LogRow] {
        LogRow.all(entries: entries, session: controls.session)
    }

    private var shownRows: [LogRow] {
        let shown = Set(days)
        return rows.filter { shown.contains(DayKey($0.startedAt, calendar: calendar)) }
    }

    public var columns: [TimelineColumn] {
        let rows = rows
        let blocks = days.map { day in
            (day, TimelineLayout.blocks(of: rows, on: day, at: time.now, calendar: calendar))
        }
        let weekendHasBlocks = blocks.contains { isWeekend($0.0) && !$0.1.isEmpty }
        let folds = scope == .week && !isWeekendOpened && !weekendHasBlocks
        var columns: [TimelineColumn] = []
        for (day, own) in blocks {
            guard folds && isWeekend(day) else {
                columns.append(.day(day, own))
                continue
            }
            if case .folded(let days) = columns.last {
                columns[columns.count - 1] = .folded(days + [day])
            } else {
                columns.append(.folded([day]))
            }
        }
        return columns
    }

    public func isWeekend(_ day: DayKey) -> Bool {
        day.noon(in: calendar).map(calendar.isDateInWeekend) ?? false
    }

    /// Time logged on a day, counted where entries start (D1).
    public func logged(on day: DayKey) -> Duration {
        rows.filter { DayKey($0.startedAt, calendar: calendar) == day }
            .reduce(.zero) { $0 + $1.activeDuration(at: time.now) }
    }

    /// The hour the grid opens at: an hour before the core window, or the earliest block if that is earlier (D3).
    public func openingHour(of columns: [TimelineColumn]) -> Int {
        let blocks = columns.flatMap(\.blocks)
        let earliest = blocks.filter { !$0.continuesBefore }.map(\.startHour).min()
        let core = max(coreStart.hour - 1, 0)
        return earliest.map { min(core, Int($0)) } ?? core
    }

    private var currentTargets: [DayKey: Duration] {
        targets.merging(pinned) { _, new in new }
    }

    public var summary: WeekSummary {
        WeekSummary.make(
            week: weekDays, entries: entries, session: controls.session, targets: currentTargets, at: time.now,
            calendar: calendar)
    }

    public var monthDays: [MonthDay] {
        let input = MonthSummary.Input(
            entries: entries, session: controls.session, targets: currentTargets, tagOrder: controls.tags.map(\.id))
        return MonthSummary.days(days, input: input, at: time.now, calendar: calendar)
    }

    public var leadingBlanks: Int {
        days.first.map { MonthSummary.leadingBlanks(before: $0, calendar: calendar) } ?? 0
    }

    /// The days of the breakdown card: those with a target or with time (D16).
    public var breakdownDays: [DayKey] {
        weekDays.filter { target(on: $0) > .zero || logged(on: $0) > .zero || overrides[$0] != nil }
    }

    public func target(on day: DayKey) -> Duration { pinned[day] ?? targets[day] ?? .zero }

    public func isOverridden(_ day: DayKey) -> Bool { overrides[day] != nil }

    // MARK: Tags

    public var legend: [LegendItem] {
        var totals: [ChronoCore.Tag.ID: Duration] = [:]
        for row in shownRows {
            for id in row.tagIDs { totals[id, default: .zero] += row.activeDuration(at: time.now) }
        }
        return controls.tags.compactMap { tag in totals[tag.id].map { LegendItem(tag: tag, duration: $0) } }
    }

    /// The week's progress bar: filled to logged over target, shared among the tags and the untagged time in
    /// proportion to their figures (D15).
    public func barSegments(of summary: WeekSummary) -> [BarSegment] {
        var parts: [(ChronoCore.Tag?, Duration)] = controls.tags.compactMap { tag in
            summary.perTag[tag.id].map { (tag, $0) }
        }
        if summary.untagged > .zero { parts.append((nil, summary.untagged)) }
        let total = parts.reduce(.zero) { $0 + $1.1 }
        guard total > .zero else { return [] }
        let fill = min(summary.fraction, 1)
        return parts.map { BarSegment(tag: $0.0, width: fill * ($0.1 / total)) }
    }

    /// The tag the other blocks are dimmed for; none once nothing shown carries it.
    public var filter: ChronoCore.Tag.ID? {
        get { chosenFilter.flatMap { id in shownRows.contains { $0.tagIDs.contains(id) } ? id : nil } }
        set { chosenFilter = newValue }
    }

    public func toggleFilter(_ id: ChronoCore.Tag.ID) {
        filter = filter == id ? nil : id
    }

    public func isDimmed(_ row: LogRow) -> Bool {
        filter.map { !row.tagIDs.contains($0) } ?? false
    }

    public func tags(of ids: [ChronoCore.Tag.ID]) -> [ChronoCore.Tag] {
        controls.tags.filter { ids.contains($0.id) }
    }

    // MARK: Selection

    public var selectedRow: LogRow? {
        rows.first { $0.id == selection }
    }

    /// What the selected block overlaps (D7).
    public var selectionOverlaps: [LogRow] {
        selection.map { TimelineLayout.overlapping($0, in: rows, at: time.now) } ?? []
    }

    public func overlaps(_ row: LogRow) -> Bool {
        !TimelineLayout.overlapping(row.id, in: rows, at: time.now).isEmpty
    }

    // MARK: Following the stores

    /// Follows the entries, targets and overrides of `range` until cancelled; the view restarts it when `range`
    /// changes.
    public func follow() async {
        let range = range
        guard let interval = TimelineSpan.interval(of: [range.lowerBound, range.upperBound], calendar: calendar)
        else { return }
        coreStart = await ScheduleRepository.load(from: stores.settings).settings.coreWindow.start
        let entryValues = stores.entries.observeEntries(overlapping: interval)
        let targetValues = targetService.observeTargets(in: range)
        let overrideValues = stores.targetOverrides.observeOverrides(in: range)
        async let first: Void = forward(entryValues) {
            $0.entries = $1
            $0.isLoaded = true
        }
        async let second: Void = forward(targetValues) { model, values in
            model.targets = values
            model.pinned = model.pinned.filter { values[$0.key] != $0.value }
        }
        async let third: Void = forward(overrideValues) { $0.overrides = $1 }
        _ = await (first, second, third)
    }

    private func forward<Value: Sendable>(
        _ values: AsyncThrowingStream<Value, any Error>, apply: @MainActor (TimelineViewModel, Value) -> Void
    ) async {
        do {
            for try await value in values { apply(self, value) }
        } catch {
            failure = TimelineStrings.loadFailed(String(describing: error))
            LogCategory.timer.logger.error("Timeline: \(String(describing: error), privacy: .public)")
        }
    }
}
