import Foundation

/// One break reminder to deliver later (spec schedule D7, D13).
public struct PlannedReminder: Sendable, Equatable, Identifiable {
    public let id: String
    public let fireAt: Date
    public let cycle: BreakCycle

    public init(id: String, fireAt: Date, cycle: BreakCycle) {
        self.id = id
        self.fireAt = fireAt
        self.cycle = cycle
    }
}

/// Computes the break reminders of a running session; nothing polls for them.
public enum ReminderPlanner {
    /// How far ahead reminders are scheduled.
    public static let horizon = Duration.hours(12)
    /// The identifier every break reminder starts with.
    public static let identifierPrefix = "chrono.break."

    /// A reminder after each stretch of `work` minutes since the session started or was last resumed. None while
    /// paused, without a session, with automation off or with the rhythm set to Off.
    public static func plan(session: ActiveSession?, settings: ScheduleSettings, now: Date) -> [PlannedReminder] {
        guard let session, session.isRunning, settings.automation.isEnabled,
            let cycle = settings.automation.rhythm.cycle
        else { return [] }
        let step = Double(cycle.work.wholeSeconds)
        let elapsed = max(0, now.timeIntervalSince(session.lastBoundary))
        let first = Int((elapsed / step).rounded(.down)) + 1
        let limit = now.addingTimeInterval(Double(horizon.wholeSeconds))
        var reminders: [PlannedReminder] = []
        var index = first
        var fireAt = session.lastBoundary.addingTimeInterval(Double(index) * step)
        while fireAt <= limit {
            reminders.append(PlannedReminder(id: identifierPrefix + String(index), fireAt: fireAt, cycle: cycle))
            index += 1
            fireAt = session.lastBoundary.addingTimeInterval(Double(index) * step)
        }
        return reminders
    }
}
