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
/// A day-long item on the timeline's all-day row (D23): a day off or a public holiday.
public enum AllDayItem: Hashable, Sendable, Identifiable {
    case dayOff(DayOffKind, DayKey)
    case holiday(String, DayKey)

    public var id: Self { self }
}

@MainActor
@Observable
public final class TimelineViewModel {
    public private(set) var scope = TimelineScope.week
    /// `nil` stands for today, so a window left open follows midnight.
    private var chosenDay: DayKey?
    /// The block the inspector shows.
    public var selection: LogRow.ID?
    var chosenFilter: ChronoCore.Tag.ID?
    /// Minutes per grid slot (D4).
    public var zoomStep: Int {
        didSet { defaults.set(zoomStep, forKey: TimelineDefaultsKey.zoom) }
    }
    public var isWeekendOpened = false

    var entries: [TimeEntry] = []
    var targets: [DayKey: Duration] = [:]
    /// Each day's marker and holiday flag (spec schedule D29).
    var statuses: [DayKey: DayStatus] = [:]
    var overrides: [DayKey: Duration] = [:]
    /// Day targets just set here, shown until the store says the same, so an older notification can't undo a click.
    var pinned: [DayKey: Duration] = [:]
    /// The saved schedule, for the core window and the default workday.
    var schedule = ScheduleDefaults.settings
    public internal(set) var isLoaded = false

    /// The open editor sheet.
    public var editor: EntryEditorViewModel? {
        didSet {
            if editor == nil, let entry = oldValue?.deletionRequested { deletionAfterSheet = entry }
        }
    }
    /// An entry the closing sheet asked to delete; `editorDismissed()` asks for confirmation.
    var deletionAfterSheet: TimeEntry?
    /// The entry whose deletion waits for a yes.
    public var pendingDeletion: TimeEntry?
    /// The default workday is being stored; a second click would be refused by the entry it just made.
    var isLoggingWorkday = false
    /// A day off waiting for a yes, because the day already has entries (spec schedule D30).
    public var pendingDayOff: PendingDayOff?
    public var failure: String?

    public let controls: TimerControlsViewModel
    /// The day-off sheet and the Days Off card (D24, D25).
    public let daysOff: DaysOffViewModel

    let stores: Stores
    let timer: TimerService
    let time: any TimeSource
    let calendar: Calendar
    let targetService: DailyTargetService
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
        daysOff = DaysOffViewModel(stores: stores, targets: targets, time: controls.time, calendar: calendar)
        today = DayKey(controls.time.now, calendar: calendar)
        let saved = defaults.integer(forKey: TimelineDefaultsKey.zoom)
        zoomStep = TimelineLimits.zoomSteps.contains(saved) ? saved : TimelineLimits.defaultZoomStep
    }

    // MARK: Days

    public var now: Date { time.now }
    /// The day it is, as of the last day change (`followDays`). Stored, so a screen that reads `range` is told when
    /// midnight moves it, and `follow()` restarts for the new days (spec timeline D2).
    public internal(set) var today: DayKey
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

    /// Something shown moves with the clock: the now line on today, or the running session (NFR AR7).
    public var movesWithTime: Bool { controls.isRunning || days.contains(today) }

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

    /// A day header: an opened weekend day folds the weekend again, any other day is selected (D5).
    public func headerClicked(_ day: DayKey) {
        if isWeekend(day) && isWeekendOpened {
            isWeekendOpened = false
        } else {
            select(day: day)
        }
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

    var shownRows: [LogRow] {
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
        let core = max(schedule.coreWindow.start.hour - 1, 0)
        return earliest.map { min(core, Int($0)) } ?? core
    }

    private var currentTargets: [DayKey: Duration] {
        targets.merging(pinned) { _, new in new }
    }

    public var summary: WeekSummary {
        WeekSummary.make(
            week: weekDays, entries: entries, session: controls.session, targets: currentTargets,
            daysOff: markedDays, at: time.now, calendar: calendar)
    }

    public var monthDays: [MonthDay] {
        let input = MonthSummary.Input(
            entries: entries, session: controls.session, targets: currentTargets,
            daysOff: statuses.compactMapValues(\.kind), tagOrder: controls.tags.map(\.id))
        return MonthSummary.days(days, input: input, at: time.now, calendar: calendar)
    }

    public var leadingBlanks: Int {
        days.first.map { MonthSummary.leadingBlanks(before: $0, calendar: calendar) } ?? 0
    }

    /// The days of the breakdown card: those with a target or with time (D16).
    public var breakdownDays: [DayKey] {
        weekDays.filter {
            target(on: $0) > .zero || logged(on: $0) > .zero || overrides[$0] != nil || dayOff(on: $0) != nil
        }
    }

    public func target(on day: DayKey) -> Duration { pinned[day] ?? targets[day] ?? .zero }

    public func isOverridden(_ day: DayKey) -> Bool { overrides[day] != nil }

    /// The marker on `day`, if any (spec schedule D30).
    public func dayOff(on day: DayKey) -> DayOffKind? { statuses[day]?.kind }

    /// The public holiday on `day` in the chosen region, by name (spec schedule D29).
    public func holidayName(on day: DayKey) -> String? { statuses[day]?.holidayName }

    /// What the all-day row shows for `day`: its marker, then its holiday (D23).
    public func allDayItems(on day: DayKey) -> [AllDayItem] {
        var items = dayOff(on: day).map { [AllDayItem.dayOff($0, day)] } ?? []
        if let name = holidayName(on: day) { items.append(.holiday(name, day)) }
        return items
    }

    /// Whether any day shown has an all-day item, so the row is worth its height.
    public var hasAllDayItems: Bool {
        days.contains { !allDayItems(on: $0).isEmpty }
    }

    /// Every marked day shown.
    var markedDays: Set<DayKey> { Set(statuses.filter { $0.value.kind != nil }.keys) }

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
}
