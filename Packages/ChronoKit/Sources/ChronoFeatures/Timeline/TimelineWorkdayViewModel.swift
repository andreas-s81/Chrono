import ChronoCore
import Foundation

/// "Log Default Workday" (spec timeline D17): one entry on the selected day from the core window's start to its end,
/// with the lunch break as a pause. A file ending in `ViewModel.swift`, so the view-model rules and coverage gate
/// apply to it.
extension TimelineViewModel {
    /// What the button would store for the selected day, or why it can't.
    public var defaultWorkday: Result<DefaultWorkday.Plan, DefaultWorkday.Refusal> {
        let day = selectedDay
        let status = statuses[day] ?? DayStatus(target: target(on: day))
        return DefaultWorkday.plan(
            on: day,
            context: DefaultWorkday.Context(
                status: status, settings: schedule, entries: entries, session: controls.session),
            at: time.now, calendar: calendar)
    }

    public var canLogDefaultWorkday: Bool {
        if case .success = defaultWorkday { !isLoggingWorkday } else { false }
    }

    /// Stores the entry in one write and selects it. It never trims or removes anything: the plan only exists for free
    /// time, and a clash that arrived since fails the write's own checks.
    public func logDefaultWorkday() async {
        guard canLogDefaultWorkday, case .success(let plan) = defaultWorkday else { return }
        isLoggingWorkday = true
        defer { isLoggingWorkday = false }
        let title = await DefaultTitle.resolve("", settings: stores.settings)
        let entry = ManualEntry.entry(
            title: title, startedAt: plan.span.start, endedAt: plan.span.end, tagIDs: [], notes: nil,
            pauses: plan.pause.map { [$0] } ?? [])
        do {
            try await stores.entries.insert(entry)
            selection = .entry(entry.id)
        } catch {
            failure = TrackerStrings.saveFailed(ErrorStrings.reason(error))
            LogCategory.timeline.logger.error("Default workday failed: \(String(describing: error), privacy: .private)")
        }
    }
}
