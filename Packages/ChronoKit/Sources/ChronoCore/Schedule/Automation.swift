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

/// What happens about lunch when a session is committed (spec schedule D34).
public enum LunchMode: String, Sendable, CaseIterable {
    /// Ask at every commit.
    case ask
    /// Deduct without asking: choosing this is the confirmation, given once.
    case automatic
}

/// The one answer every commit path follows (spec schedule D34). The deduction is the pause it would add.
public enum LunchDecision: Sendable, Equatable {
    case none
    case ask(Pause)
    case deduct(Pause)
}

/// The lunch deduction rule (spec schedule D9): propose `deduction` after `threshold` of work without a break that
/// long. Applied only after the user confirms it, at the commit or once by choosing `.automatic` (D34).
public struct LunchRule: Sendable, Equatable {
    /// The rule's own switch, under the master switch (D6, D9).
    public var isEnabled: Bool
    public var deduction: Duration
    public var threshold: Duration
    /// When the break starts: in a default workday, and where a deduction is placed (spec schedule D9). The proposal
    /// itself doesn't use it.
    public var start: TimeOfDay
    public var mode: LunchMode

    public init(
        deduction: Duration, threshold: Duration, start: TimeOfDay = ScheduleLimits.defaultLunchStart,
        isEnabled: Bool = true, mode: LunchMode = .ask
    ) {
        self.isEnabled = isEnabled
        self.deduction = deduction
        self.threshold = threshold
        self.start = start
        self.mode = mode
    }

    /// The break from `start` for `deduction`, in minutes after midnight.
    public var minutes: Range<Int> { start.minutes..<(start.minutes + Int(deduction.wholeMinutes)) }

    /// The deduction to propose when committing `session` at `now`, or `nil`; `nil` while the rule is off.
    public func proposedDeduction(for session: ActiveSession, at now: Date) -> Duration? {
        guard isEnabled, TimerRules.activeDuration(of: session, at: now) >= threshold else { return nil }
        let hasBreak = session.pauses.contains { Duration.between($0.startedAt, $0.endedAt) >= deduction }
        let openBreak = session.pausedSince.map { Duration.between($0, now) >= deduction } ?? false
        return hasBreak || openBreak ? nil : deduction
    }

    /// Where a `deduction` goes when `session` is committed at `now` (D9): from `start` on the session's first day,
    /// moved just enough to lie inside the session's span.
    public func pause(lasting deduction: Duration, in session: ActiveSession, at now: Date, calendar: Calendar)
        -> Pause
    {
        let first = session.firstStartedAt
        let preferred = start.date(on: DayKey(first, calendar: calendar), calendar: calendar) ?? first
        let latest = TimerRules.end(of: session, at: now).addingTimeInterval(-deduction.timeInterval)
        let begins = max(first, min(preferred, latest))
        return Pause(startedAt: begins, endedAt: begins.addingTimeInterval(deduction.timeInterval))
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

    /// Whether the lunch rule is on: the master switch and its own (D6, D9).
    public var lunchApplies: Bool { isEnabled && lunch.isEnabled }

    /// What to do about lunch when committing `session` at `now` (D34).
    public func lunchDecision(for session: ActiveSession, at now: Date, calendar: Calendar) -> LunchDecision {
        guard isEnabled, let deduction = lunch.proposedDeduction(for: session, at: now) else { return .none }
        let pause = lunch.pause(lasting: deduction, in: session, at: now, calendar: calendar)
        switch lunch.mode {
        case .ask: return .ask(pause)
        case .automatic: return .deduct(pause)
        }
    }
}
