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

    /// The figures' inputs, rebuilt whenever one of the sources changes; consistent with one `period`.
    private(set) var aggregates: AnalyticsAggregates?
    private var session: ActiveSession?
    private var entries: [TimeEntry] = []
    private var previousWholeTotal = Duration.zero
    private var previousLastDay: [TimeEntry] = []
    private var targets: [DayKey: Duration] = [:]
    private var waiting = Set(Feed.allCases)
    private var period: AnalyticsPeriod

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
        failure = nil
        period = .make(range, today: DayKey(time.now, calendar: calendar))
        waiting = Set(Feed.allCases)
        guard let window = period.entryInterval(calendar: calendar) else { return }
        let first = min(period.days.first ?? period.today, DayKey(window.start, calendar: calendar))
        async let one: Void = forward(stores.entries.observeEntries(overlapping: window), feed: .entries) {
            $0.entries = $1
        }
        async let two: Void = followPrevious()
        async let three: Void = forward(targetService.observeTargets(in: first...period.today), feed: .targets) {
            $0.targets = $1
        }
        async let four: Void = forward(stores.tags.observeTags(includeArchived: true), feed: .tags) {
            $0.tags = TagRules.sorted($1)
        }
        async let five: Void = forwardSession()
        _ = await (one, two, three, four, five)
    }

    /// The previous period: its whole days as a total, its last day as entries for the same-moment cut (D3, D15).
    private func followPrevious() async {
        if let whole = period.previousWholeInterval(calendar: calendar) {
            async let totals: Void = forward(stores.entries.observeTotals(startingIn: whole), feed: .previousTotal) {
                $0.previousWholeTotal = $1.overall.activeDuration
            }
            async let last: Void = followLastDay()
            _ = await (totals, last)
        } else {
            // `nil` would mean all time to the store: a period without whole earlier days has no total to ask for.
            previousWholeTotal = .zero
            arrived(.previousTotal)
            await followLastDay()
        }
    }

    private func followLastDay() async {
        guard let last = period.previousLastInterval(calendar: calendar) else {
            previousLastDay = []
            arrived(.previousLastDay)
            return
        }
        await forward(stores.entries.observeEntries(overlapping: last), feed: .previousLastDay) {
            $0.previousLastDay = $1
        }
    }

    private func forwardSession() async {
        do {
            for try await value in stores.activeSession.observe() { session = value }
        } catch {
            fail(error)
        }
    }

    private func forward<Value: Sendable>(
        _ values: AsyncThrowingStream<Value, any Error>, feed: Feed,
        apply: @MainActor (AnalyticsViewModel, Value) -> Void
    ) async {
        do {
            for try await value in values {
                apply(self, value)
                arrived(feed)
            }
        } catch {
            fail(error)
        }
    }

    /// Rebuilds the figures' inputs once every source has delivered, and after that at every change.
    private func arrived(_ feed: Feed) {
        waiting.remove(feed)
        guard waiting.isEmpty else { return }
        aggregates = AnalyticsAggregates(
            AnalyticsInput(
                period: period, entries: entries, previousWholeTotal: previousWholeTotal,
                previousLastDay: previousLastDay, targets: targets, tagOrder: tags.map(\.id)),
            calendar: calendar)
    }

    private func fail(_ error: any Error) {
        failure = AnalyticsStrings.loadFailed(String(describing: error))
        LogCategory.timer.logger.error("Analytics: \(String(describing: error), privacy: .public)")
    }
}

extension AnalyticsViewModel {
    /// The time the figures are read at.
    public var now: Date { time.now }
}
