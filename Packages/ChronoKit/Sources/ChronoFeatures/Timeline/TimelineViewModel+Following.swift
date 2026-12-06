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
            failure = TimelineStrings.loadFailed(ErrorStrings.reason(error))
            LogCategory.timeline.logger.error("Timeline: \(String(describing: error), privacy: .private)")
        }
    }
}
