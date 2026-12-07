import ChronoCore
import Foundation
import Observation

/// The analytics screen: the chosen range and the data behind its figures (spec analytics D1, D15). The figures
/// themselves are computed by `report(at:)` at the moment of reading. One instance for the app's lifetime.
@MainActor
@Observable
public final class AnalyticsViewModel {
    /// What the figures wait for after a (re)start before they show: each source's first value.
    private enum Feed: CaseIterable {
        case entries, previousTotal, previousLastDay, targets, tags
    }

    public private(set) var range = AnalyticsRange.standard
    /// The trend bar under the pointer (D7).
    public var hoveredDay: DayKey?
    public private(set) var tags: [ChronoCore.Tag] = []
    public var failure: String?
    /// The Overtime card's balance and months (D19–D24): schedule's rules, so it equals the sidebar footer.
    public let overtime: OvertimeViewModel

    /// The figures' inputs, rebuilt whenever one of the sources changes; consistent with one `period`.
    private(set) var aggregates: AnalyticsAggregates?
    private var session: ActiveSession?
    private var entries: [TimeEntry] = []
    private var previousWholeTotal = Duration.zero
    private var previousLastDay: [TimeEntry] = []
    private var targets: [DayKey: Duration] = [:]
    private var daysOff: Set<DayKey> = []
    private var waiting = Set(Feed.allCases)
    private var period: AnalyticsPeriod
    /// Counts the follows. A value from an older one is dropped: when the range changes, the view starts a new
    /// follow before the old one has stopped, and the two must not mix periods.
    private var generation = 0

    let stores: Stores
    let time: any TimeSource
    let calendar: Calendar
    private let targetService: DailyTargetService
    private let days: any DayChangeSource

    public init(
        stores: Stores, targets: DailyTargetService, days: any DayChangeSource, time: any TimeSource,
        calendar: Calendar
    ) {
        self.stores = stores
        targetService = targets
        self.days = days
        self.time = time
        self.calendar = calendar
        period = .make(.standard, today: DayKey(time.now, calendar: calendar))
        overtime = OvertimeViewModel(
            stores: stores, targets: targets, calendar: calendar, monthCount: AnalyticsLimits.overtimeMonths)
    }

    public var isLoaded: Bool { aggregates != nil }

    public func show(_ range: AnalyticsRange) {
        self.range = range
        hoveredDay = nil
    }

    public func tagNames() -> [ChronoCore.Tag.ID: String] {
        Dictionary(uniqueKeysWithValues: tags.map { ($0.id, $0.name) })
    }

    public func tag(_ id: ChronoCore.Tag.ID) -> ChronoCore.Tag? {
        tags.first { $0.id == id }
    }

    /// Every figure at `now`, the running session included; `nil` until the data has arrived.
    public func report(at now: Date) -> AnalyticsReport? {
        aggregates?.report(session: session, at: now, calendar: calendar)
    }

    // MARK: Following the stores

    /// Follows the stores for the chosen range until cancelled, moving on at every day change. The view restarts it
    /// when the range changes.
    public func run() async {
        let changes = days.dayChanges()
        var iterator = changes.makeAsyncIterator()
        while !Task.isCancelled {
            let current = Task { await follow() }
            let changed: Void? = await iterator.next()
            current.cancel()
            await current.value
            if changed == nil { return }
        }
    }

    private func follow() async {
        generation += 1
        let token = generation
        failure = nil
        period = .make(range, today: DayKey(time.now, calendar: calendar))
        waiting = Set(Feed.allCases)
        guard let window = period.entryInterval(calendar: calendar) else { return }
        let first = min(period.days.first ?? period.today, DayKey(window.start, calendar: calendar))
        let entries = stores.entries.observeEntries(overlapping: window)
        async let one: Void = forward(entries, feed: .entries, token: token) { $0.entries = $1 }
        async let two: Void = followPrevious(token: token)
        let statuses = targetService.observeStatuses(in: first...period.today)
        async let three: Void = forward(statuses, feed: .targets, token: token) {
            $0.targets = $1.mapValues(\.target)
            $0.daysOff = Set($1.filter { $0.value.kind != nil }.keys)
        }
        let tags = stores.tags.observeTags(includeArchived: true)
        async let four: Void = forward(tags, feed: .tags, token: token) { $0.tags = TagRules.sorted($1) }
        async let five: Void = forwardSession(token: token)
        // Through yesterday, so it moves on with the day like the rest (D24).
        async let six: Void = overtime.follow(today: period.today)
        _ = await (one, two, three, four, five, six)
    }

    /// The previous period: its whole days as a total, its last day as entries for the same-moment cut (D3, D15).
    private func followPrevious(token: Int) async {
        if let whole = period.previousWholeInterval(calendar: calendar) {
            let totals = stores.entries.observeTotals(startingIn: whole)
            async let total: Void = forward(totals, feed: .previousTotal, token: token) {
                $0.previousWholeTotal = $1.overall.activeDuration
            }
            async let last: Void = followLastDay(token: token)
            _ = await (total, last)
        } else {
            // `nil` would mean all time to the store: a period without whole earlier days has no total to ask for.
            previousWholeTotal = .zero
            arrived(.previousTotal)
            await followLastDay(token: token)
        }
    }

    private func followLastDay(token: Int) async {
        guard let last = period.previousLastInterval(calendar: calendar) else {
            previousLastDay = []
            arrived(.previousLastDay)
            return
        }
        await forward(stores.entries.observeEntries(overlapping: last), feed: .previousLastDay, token: token) {
            $0.previousLastDay = $1
        }
    }

    private func forwardSession(token: Int) async {
        do {
            for try await value in stores.activeSession.observe() where token == generation { session = value }
        } catch {
            fail(error, token: token)
        }
    }

    private func forward<Value: Sendable>(
        _ values: AsyncThrowingStream<Value, any Error>, feed: Feed, token: Int,
        apply: @MainActor (AnalyticsViewModel, Value) -> Void
    ) async {
        do {
            for try await value in values where token == generation {
                apply(self, value)
                arrived(feed)
            }
        } catch {
            fail(error, token: token)
        }
    }

    /// Rebuilds the figures' inputs once every source has delivered, and after that at every change.
    private func arrived(_ feed: Feed) {
        waiting.remove(feed)
        guard waiting.isEmpty else { return }
        aggregates = AnalyticsAggregates(
            AnalyticsInput(
                period: period, entries: entries, previousWholeTotal: previousWholeTotal,
                previousLastDay: previousLastDay, targets: targets, daysOff: daysOff, tagOrder: tags.map(\.id)),
            calendar: calendar)
    }

    /// Shows the failure instead of figures that would no longer follow the data (AR9).
    private func fail(_ error: any Error, token: Int) {
        guard token == generation else { return }
        aggregates = nil
        failure = AnalyticsStrings.loadFailed(ErrorStrings.reason(error))
        LogCategory.analytics.logger.error("Analytics: \(String(describing: error), privacy: .private)")
    }
}

extension AnalyticsViewModel {
    /// The time the figures are read at.
    public var now: Date { time.now }
}
