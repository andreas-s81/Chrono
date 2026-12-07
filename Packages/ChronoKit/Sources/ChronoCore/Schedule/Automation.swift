import Foundation

/// How long the Mac must be idle before Chrono asks about the time (spec schedule D10).
public enum IdleThreshold: Int, Sendable, CaseIterable {
    case two = 2
    case five = 5
    case ten = 10
    case fifteen = 15
    case thirty = 30

    public var duration: Duration { .minutes(rawValue) }
}

/// One stretch of work and the break after it.
public struct BreakCycle: Sendable, Equatable {
    public let work: Duration
    public let rest: Duration

    public init(work: Duration, rest: Duration) {
        self.work = work
        self.rest = rest
    }
}

/// A micro-break rhythm preset, or no break reminders at all (spec schedule D7).
public enum BreakRhythm: String, Sendable, CaseIterable {
    case standard
    case pomodoro
    case deepSprint
    case off

    /// The work and rest of a preset; `nil` when break reminders are off.
    public var cycle: BreakCycle? {
        switch self {
        case .standard: BreakCycle(work: .minutes(50), rest: .minutes(10))
        case .pomodoro: BreakCycle(work: .minutes(25), rest: .minutes(5))
        case .deepSprint: BreakCycle(work: .minutes(90), rest: .minutes(20))
        case .off: nil
        }
    }
}

/// The lunch deduction rule (spec schedule D9): propose `deduction` after `threshold` of work without a break that
/// long. Never applied without the user's confirmation.
public struct LunchRule: Sendable, Equatable {
    public var deduction: Duration
    public var threshold: Duration
    /// When the break starts in a default workday (spec schedule D9). The proposal itself doesn't use it.
    public var start: TimeOfDay

    public init(deduction: Duration, threshold: Duration, start: TimeOfDay = ScheduleLimits.defaultLunchStart) {
        self.deduction = deduction
        self.threshold = threshold
        self.start = start
    }

    /// The break from `start` for `deduction`, in minutes after midnight.
    public var minutes: Range<Int> { start.minutes..<(start.minutes + Int(deduction.wholeMinutes)) }

    /// The deduction to propose when committing `session` at `now`, or `nil`.
    public func proposedDeduction(for session: ActiveSession, at now: Date) -> Duration? {
        guard TimerRules.activeDuration(of: session, at: now) >= threshold else { return nil }
        let hasBreak = session.pauses.contains { Duration.between($0.startedAt, $0.endedAt) >= deduction }
        let openBreak = session.pausedSince.map { Duration.between($0, now) >= deduction } ?? false
        return hasBreak || openBreak ? nil : deduction
    }
}

/// The "Automatic Breaks & Ergonomics" card: one master switch over lunch, idle and break reminders (D6).
public struct Automation: Sendable, Equatable {
    public var isEnabled: Bool
    public var lunch: LunchRule
    public var idleThreshold: IdleThreshold
    public var rhythm: BreakRhythm

    public init(isEnabled: Bool, lunch: LunchRule, idleThreshold: IdleThreshold, rhythm: BreakRhythm) {
        self.isEnabled = isEnabled
        self.lunch = lunch
        self.idleThreshold = idleThreshold
        self.rhythm = rhythm
    }

    /// `lunch.proposedDeduction`, or `nil` while automation is off.
    public func proposedLunchDeduction(for session: ActiveSession, at now: Date) -> Duration? {
        isEnabled ? lunch.proposedDeduction(for: session, at: now) : nil
    }
}
