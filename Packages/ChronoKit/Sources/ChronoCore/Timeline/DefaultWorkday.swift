import Foundation

/// The "Log default workday" button's rules (spec timeline D17): one entry from the core window's start to its
/// end on a day with a target, with the lunch break as a pause, into free time only.
public enum DefaultWorkday {
    /// What the button would store.
    public struct Plan: Sendable, Equatable {
        public var span: DateInterval
        /// The lunch break, when the lunch rule is on and it lies wholly inside `span`.
        public var pause: Pause?

        public var activeDuration: Duration {
            Duration.between(span.start, span.end) - (pause?.duration ?? .zero)
        }
    }

    /// Why the button is disabled.
    public enum Refusal: Error, Sendable, Equatable {
        case future
        /// A weekend, a public holiday that lowers the target, or a target set to 0.
        case noTarget
        case dayOff(DayOffKind)
        case hasEntries
        case timerRunning
        /// Today, and the window has hardly begun.
        case tooEarly
    }

    /// Everything the rules look at.
    public struct Context: Sendable {
        public var status: DayStatus
        public var settings: ScheduleSettings
        public var entries: [TimeEntry]
        public var session: ActiveSession?

        public init(status: DayStatus, settings: ScheduleSettings, entries: [TimeEntry], session: ActiveSession?) {
            self.status = status
            self.settings = settings
            self.entries = entries
            self.session = session
        }
    }

    /// The step today's end is rounded down to, like ⌘N's (tracker D15).
    private static let stepMinutes = TrackerLimits.manualEntryStepMinutes

    public static func plan(on day: DayKey, context: Context, at now: Date, calendar: Calendar) -> Result<Plan, Refusal>
    {
        let today = DayKey(now, calendar: calendar)
        if day > today { return .failure(.future) }
        if let kind = context.status.kind { return .failure(.dayOff(kind)) }
        if context.status.target <= .zero { return .failure(.noTarget) }
        let window = context.settings.coreWindow
        guard let start = EntryPlacement.date(on: day, minutes: window.start.minutes, calendar: calendar),
            let windowEnd = EntryPlacement.date(on: day, minutes: window.end.minutes, calendar: calendar)
        else { return .failure(.noTarget) }
        let end = day == today ? min(windowEnd, rounded(now, calendar: calendar)) : windowEnd
        guard Duration.between(start, end) >= TimerRules.minimumCommittable else { return .failure(.tooEarly) }
        if let session = context.session, session.firstStartedAt < end, max(now, session.firstStartedAt) > start {
            return .failure(.timerRunning)
        }
        guard !context.entries.contains(where: { $0.startedAt < end && $0.endedAt > start }) else {
            return .failure(.hasEntries)
        }
        let span = DateInterval(start: start, end: end)
        return .success(Plan(span: span, pause: lunch(context.settings, on: day, within: span, calendar: calendar)))
    }

    /// The lunch break as a pause, if the lunch rule is on and the break fits inside `span` (D6, D8).
    private static func lunch(
        _ settings: ScheduleSettings, on day: DayKey, within span: DateInterval, calendar: Calendar
    )
        -> Pause?
    {
        guard settings.automation.lunchApplies else { return nil }
        let minutes = settings.automation.lunch.minutes
        guard let from = EntryPlacement.date(on: day, minutes: minutes.lowerBound, calendar: calendar),
            let to = EntryPlacement.date(on: day, minutes: minutes.upperBound, calendar: calendar),
            from >= span.start, to <= span.end
        else { return nil }
        return Pause(startedAt: from, endedAt: to, kind: .manual)
    }

    /// Now rounded down to the step.
    private static func rounded(_ now: Date, calendar: Calendar) -> Date {
        let minute = EntryPlacement.wholeMinute(now, calendar: calendar)
        let past = calendar.component(.minute, from: minute) % stepMinutes
        return calendar.date(byAdding: .minute, value: -past, to: minute) ?? minute
    }
}
