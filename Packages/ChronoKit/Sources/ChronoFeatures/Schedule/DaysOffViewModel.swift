import ChronoCore
import Foundation
import Observation

/// The Days Off card and its sheet (spec schedule D30): the marked ranges of the previous, this and the next year,
/// the per-year counts, and the sheet that marks a range. Markers are data, not settings: every change is written at
/// once, outside the draft and Save of the schedule (D1).
@MainActor
@Observable
public final class DaysOffViewModel {
    /// Runs of marked days, oldest first.
    public private(set) var rows: [DayOffRow] = []
    /// Per year, newest first, how many days of each kind are marked.
    public private(set) var yearCounts: [YearCounts] = []
    /// A failed write, shown as an alert.
    public var failure: String?

    // The sheet.
    public var isAdding = false
    public var kind = DayOffKind.vacation
    public var from = Date.distantPast
    public var to = Date.distantPast
    /// What the sheet would do; `nil` until worked out, or while `to` is before `from`.
    public private(set) var plan: DayOffPlan?

    /// The years the card follows, around today.
    private static let followedYearsBefore = 1
    private static let followedYearsAfter = 1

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
    }

    /// One year's counts, for the line under the list.
    public struct YearCounts: Equatable, Identifiable, Sendable {
        public var year: Int
        public var counts: [DayOffKind: Int]
        public var id: Int { year }
    }

    // MARK: Following

    /// Follows the markers, and what decides whether a day between two of them can be marked, until cancelled.
    public func run() async {
        do {
            for try await new in targets.observeStatuses(in: window) {
                statuses = new
                refreshRows()
            }
        } catch {
            LogCategory.schedule.logger.error("Days off card: \(String(describing: error), privacy: .private)")
        }
    }

    private var today: DayKey { DayKey(time.now, calendar: calendar) }

    private var window: ClosedRange<DayKey> {
        let year = today.year
        let first = DayKey(year: year - Self.followedYearsBefore, month: 1, day: 1)
        let last = DayKey(year: year + Self.followedYearsAfter, month: 12, day: 31)
        return first...last
    }

    private func refreshRows() {
        let markers = statuses.compactMapValues(\.kind)
        // Only unmarked days between two markers are asked about, and those expect nothing when they can't be marked.
        rows = DayOffRules.rows(markers) { [statuses] in statuses[$0]?.target == .zero }
        yearCounts = Set(markers.keys.map(\.year)).sorted(by: >).map {
            YearCounts(year: $0, counts: DayOffRules.counts(markers, in: $0))
        }
    }

    // MARK: Actions

    public func remove(_ row: DayOffRow) async {
        let days = statuses.filter { $0.value.kind == row.kind && $0.key >= row.first && $0.key <= row.last }.keys
        await write(nil, for: days.sorted())
    }

    /// Opens the sheet on today, as vacation.
    public func beginAdding() async {
        let now = time.now
        kind = .vacation
        from = now
        to = now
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
            LogCategory.schedule.logger.error("Marking days off: \(String(describing: error), privacy: .private)")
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

    /// "2026 · Vacation 14 · Sick day 2".
    public func line(of year: YearCounts) -> String {
        DayOffKind.allCases.compactMap { kind in
            year.counts[kind].map { DayOffStrings.count(DayOffStrings.chip(kind), $0) }
        }.reduce(String(year.year)) { DayOffStrings.joined($0, $1) }
    }
}
