import ChronoCore
import Foundation

/// Following the stores and the calendar day (spec timeline).
extension TimelineViewModel {
    /// Moves `today` on at every day change until cancelled. Started once with the app: the window may stay open
    /// over midnight, and a hidden screen comes back on the right day.
    public func followDays(_ days: any DayChangeSource) async {
        dayChanged()
        for await _ in days.dayChanges() {
            dayChanged()
        }
    }

    /// Reads the day from the clock again.
    func dayChanged() {
        let now = DayKey(time.now, calendar: calendar)
        if today != now { today = now }
    }

    /// Follows the entries, targets and overrides of `range` until cancelled; the view restarts it when `range`
    /// changes.
    public func follow() async {
        let range = range
        guard let interval = TimelineSpan.interval(of: [range.lowerBound, range.upperBound], calendar: calendar)
        else { return }
        schedule = await ScheduleRepository.load(from: stores.settings).settings
        let entryValues = stores.entries.observeEntries(overlapping: interval)
        let statusValues = targetService.observeStatuses(in: range)
        let overrideValues = stores.targetOverrides.observeOverrides(in: range)
        async let first: Void = forward(entryValues) {
            $0.entries = $1
            $0.isLoaded = true
        }
        async let second: Void = forward(statusValues) { model, values in
            let targets = values.mapValues(\.target)
            model.statuses = values
            model.targets = targets
            model.pinned = model.pinned.filter { targets[$0.key] != $0.value }
        }
        async let third: Void = forward(overrideValues) { $0.overrides = $1 }
        async let fourth: Void = followSchedule()
        _ = await (first, second, third, fourth)
    }

    /// The schedule changes under the screen: the core window and the lunch break move the default workday.
    private func followSchedule() async {
        for await loaded in ScheduleRepository.observe(stores.settings) { schedule = loaded.settings }
    }

    private func forward<Value: Sendable>(
        _ values: AsyncThrowingStream<Value, any Error>, apply: @MainActor (TimelineViewModel, Value) -> Void
    ) async {
        do {
            for try await value in values { apply(self, value) }
        } catch {
            failure = TimelineStrings.loadFailed(ErrorStrings.reason(error))
            LogCategory.timeline.logger.error("Timeline: \(String(describing: error), privacy: .private)")
        }
    }
}
