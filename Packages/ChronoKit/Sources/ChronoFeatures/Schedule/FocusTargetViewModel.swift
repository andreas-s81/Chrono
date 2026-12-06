import ChronoCore
import Foundation
import Observation

/// The sidebar footer (spec schedule D21, D22): today's logged time against today's target.
@MainActor
@Observable
public final class FocusTargetViewModel {
    private var entries: [TimeEntry] = []
    private var session: ActiveSession?
    /// Counts the follows. A value from an older one is dropped: the card may start a new run before the old one
    /// has stopped, and an old day's data must not land on the new day.
    private var generation = 0
    /// Today's target; zero on a day off.
    public private(set) var target = Duration.zero
    /// Today's marker, if the day is marked (spec schedule D30).
    public private(set) var dayOffKind: DayOffKind?
    /// The overtime balance shown under the progress (spec schedule D25).
    public let overtime: OvertimeViewModel

    private let stores: Stores
    private let targets: DailyTargetService
    private let days: any DayChangeSource
    private let time: any TimeSource
    private let calendar: Calendar

    public init(
        stores: Stores, targets: DailyTargetService, days: any DayChangeSource, time: any TimeSource,
        calendar: Calendar
    ) {
        self.stores = stores
        self.targets = targets
        overtime = OvertimeViewModel(stores: stores, targets: targets, calendar: calendar)
        self.days = days
        self.time = time
        self.calendar = calendar
    }

    /// While this is true the card redraws once a minute.
    public var isRunning: Bool { session?.isRunning ?? false }

    public var logged: Duration {
        LoggedTime.today(entries: entries, session: session, at: time.now, calendar: calendar)
    }

    /// Logged over target, for a progress bar; zero on a day off.
    public var fraction: Double {
        target > .zero ? logged / target : 0
    }

    /// "6h 40m / 8h", "6h 40m / day off", "0h / Vacation" or "0h / 8h · TOIL" (spec schedule D30).
    public func value(locale: Locale) -> String {
        let style = DurationFormat.compact.locale(locale)
        let logged = logged.formatted(style)
        guard target > .zero else {
            guard let dayOffKind else { return ScheduleStrings.dayOffTarget(logged) }
            return SharedStrings.ratio(logged, DayOffStrings.name(dayOffKind))
        }
        let ratio = SharedStrings.ratio(logged, target.formatted(style))
        guard let dayOffKind else { return ratio }
        return DayOffStrings.marked(ratio, kind: dayOffKind)
    }

    /// "Overtime +2h 5m"; `nil` while there is none, or the balance isn't worked out yet.
    public func overtimeText(locale: Locale) -> String? {
        guard overtime.isLoaded, overtime.total != .zero else { return nil }
        return ScheduleStrings.overtime(overtime.total, locale: locale)
    }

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
        guard let day = calendar.dateInterval(of: .day, for: now) else { return }
        let key = DayKey(now, calendar: calendar)
        let entryValues = stores.entries.observeEntries(overlapping: day)
        let sessionValues = stores.activeSession.observe()
        let targetValues = targets.observeStatuses(in: key...key)
        generation += 1
        let token = generation
        async let first: Void = forward(entryValues, token: token) { $0.entries = $1 }
        async let second: Void = forward(sessionValues, token: token) { $0.session = $1 }
        async let third: Void = forward(targetValues, token: token) {
            $0.target = $1[key]?.target ?? .zero
            $0.dayOffKind = $1[key]?.kind
        }
        async let balance: Void = overtime.follow(today: key)
        _ = await (first, second, third, balance)
    }

    private func forward<Value: Sendable>(
        _ values: AsyncThrowingStream<Value, any Error>, token: Int,
        apply: @MainActor (FocusTargetViewModel, Value) -> Void
    ) async {
        do {
            for try await value in values where token == generation { apply(self, value) }
        } catch {
            LogCategory.schedule.logger.error("Focus target: \(String(describing: error), privacy: .private)")
        }
    }
}
