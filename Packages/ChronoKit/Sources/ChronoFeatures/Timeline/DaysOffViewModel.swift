import ChronoCore
import Foundation
import Observation

/// The timeline's Days Off card and day-off sheet (spec timeline D24, D25; rules in schedule D28, D30): the marked
/// ranges and counts of one year, and the sheet that marks a range. Markers are data: every change is written at once.
@MainActor
@Observable
public final class DaysOffViewModel {
    /// Runs of marked days, oldest first.
    public private(set) var rows: [DayOffRow] = []
    /// How many days of each kind are marked in `year`.
    public private(set) var counts: [DayOffKind: Int] = [:]
    /// The year the card shows: the timeline's selected day's (D25).
    public private(set) var year: Int
    /// A failed write, shown as an alert.
    public var failure: String?

    // The sheet.
    public var isAdding = false
    public var kind = DayOffKind.vacation
    public var from = Date.distantPast
    public var to = Date.distantPast
    /// What the sheet would do; `nil` until worked out, or while `to` is before `from`.
    public private(set) var plan: DayOffPlan?

    private var statuses: [DayKey: DayStatus] = [:]
    private let stores: Stores
    private let targets: DailyTargetService
    private let time: any TimeSource
    private let calendar: Calendar

    init(stores: Stores, targets: DailyTargetService, time: any TimeSource, calendar: Calendar) {
        self.stores = stores
        self.targets = targets
        self.time = time
        self.calendar = calendar
        year = DayKey(time.now, calendar: calendar).year
    }

    // MARK: Following

    /// Follows the markers of `year`, and what decides whether a day between two of them can be marked, until
    /// cancelled. The card restarts it when the selected day moves to another year.
    public func run(year: Int) async {
        if year != self.year {
            self.year = year
            statuses = [:]
            refreshRows()
        }
        do {
            for try await new in targets.observeStatuses(in: window) {
                statuses = new
                refreshRows()
            }
        } catch {
            LogCategory.timeline.logger.error("Days off card: \(String(describing: error), privacy: .private)")
        }
    }

    /// The whole of `year`: a range across New Year shows only this year's part, and Remove removes only that.
    private var window: ClosedRange<DayKey> {
        DayKey(year: year, month: 1, day: 1)...DayKey(year: year, month: 12, day: 31)
    }

    private func refreshRows() {
        let markers = statuses.compactMapValues(\.kind)
        // Only unmarked days between two markers are asked about, and those expect nothing when they can't be marked.
        rows = DayOffRules.rows(markers) { [statuses] in statuses[$0]?.target == .zero }
        counts = DayOffRules.counts(markers, in: year)
    }

    // MARK: Actions

    public func remove(_ row: DayOffRow) async {
        let days = statuses.filter { $0.value.kind == row.kind && $0.key >= row.first && $0.key <= row.last }.keys
        await write(nil, for: days.sorted())
    }

    /// Opens the sheet with `kind` chosen, from and to on `day` (the timeline's selected day, D24).
    public func beginAdding(_ kind: DayOffKind, on day: DayKey) async {
        let date = day.noon(in: calendar) ?? time.now
        self.kind = kind
        from = date
        to = date
        isAdding = true
        await refreshPlan()
    }

    /// Works out what the sheet would do; the sheet calls it whenever its dates change.
    public func refreshPlan() async {
        guard let range = chosenRange else {
            plan = nil
            return
        }
        plan = try? await targets.planDaysOff(in: range)  // best-effort: the line stays as it was
    }

    public var chosenRange: ClosedRange<DayKey>? {
        let first = DayKey(from, calendar: calendar)
        let last = DayKey(to, calendar: calendar)
        return first <= last ? first...last : nil
    }

    public var canAdd: Bool { !(plan?.markable.isEmpty ?? true) }

    /// Marks the markable days of the range and closes the sheet.
    public func add() async {
        guard let plan, canAdd else { return }
        if await write(kind, for: plan.markable) { isAdding = false }
    }

    @discardableResult
    private func write(_ kind: DayOffKind?, for days: [DayKey]) async -> Bool {
        do {
            try await stores.daysOff.setDaysOff(kind, for: days)
            return true
        } catch {
            failure = DayOffStrings.failed(ErrorStrings.reason(error))
            LogCategory.timeline.logger.error("Marking days off: \(String(describing: error), privacy: .private)")
            return false
        }
    }

    // MARK: What is shown

    /// "10 days will be marked · skips 4 days outside your workweek and Mon 3 Oct (public holiday)".
    public func previewLine(locale: Locale) -> String? {
        guard let plan else { return nil }
        guard !plan.markable.isEmpty else { return DayOffStrings.nothingToMark }
        let marked = DayOffStrings.willBeMarked(ScheduleStrings.dayCount(plan.markable.count))
        guard !plan.skipped.isEmpty else { return marked }
        return DayOffStrings.joined(marked, DayOffStrings.skips(skipParts(plan, locale: locale), locale: locale))
    }

    /// "Entries exist on 3 days", while some of the days to mark already have entries (D7).
    public var entriesWarning: String? {
        guard let count = plan?.daysWithEntries, count > 0 else { return nil }
        return DayOffStrings.entriesExist(ScheduleStrings.dayCount(count))
    }

    private func skipParts(_ plan: DayOffPlan, locale: Locale) -> [String] {
        let outside = plan.skipped.filter { $0.reason == .notWorkday }.count
        var parts = outside > 0 ? [DayOffStrings.outsideWorkweek(ScheduleStrings.dayCount(outside))] : []
        for skip in plan.skipped where skip.reason != .notWorkday {
            parts.append(DayOffStrings.skippedDay(date(skip.day, locale: locale), reason: skip.reason))
        }
        return parts
    }

    /// "Mon 3 Aug".
    public func date(_ day: DayKey, locale: Locale) -> String {
        guard let noon = day.noon(in: calendar) else { return day.description }
        var style = Date.FormatStyle(locale: locale).weekday(.abbreviated).month(.abbreviated).day()
        style.timeZone = calendar.timeZone
        return noon.formatted(style)
    }

    /// "Mon 3 Aug – Fri 14 Aug · Vacation · 10 days".
    public func title(of row: DayOffRow, locale: Locale) -> String {
        let range =
            row.first == row.last
            ? date(row.first, locale: locale)
            : TrackerViewStrings.range(date(row.first, locale: locale), date(row.last, locale: locale))
        return DayOffStrings.joined(
            DayOffStrings.joined(range, DayOffStrings.name(row.kind)), ScheduleStrings.dayCount(row.count))
    }

    /// "Vacation 14 · Sick 2 · TOIL 1" for `year`; `nil` when nothing is marked.
    public var countsLine: String? {
        let parts = DayOffKind.allCases.compactMap { kind in
            counts[kind].map { DayOffStrings.count(DayOffStrings.chip(kind), $0) }
        }
        guard let first = parts.first else { return nil }
        return parts.dropFirst().reduce(first) { DayOffStrings.joined($0, $1) }
    }
}
