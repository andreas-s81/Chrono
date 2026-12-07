import Foundation

/// A stretch of time the Mac was idle while the timer ran.
public struct IdlePeriod: Sendable, Equatable {
    public var start: Date
    public var end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = end
    }

    public var duration: Duration { .between(start, end) }
}

/// The question put to the user on return (spec schedule D11).
public struct IdlePrompt: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let period: IdlePeriod
    /// The away time began after the evening or crossed midnight, so Stop is offered first (spec automation D6).
    public let offersStop: Bool

    public init(id: UUID = UUID(), period: IdlePeriod, offersStop: Bool = false) {
        self.id = id
        self.period = period
        self.offersStop = offersStop
    }

    /// The answers offered, the first being the default.
    public var choices: [IdleChoice] {
        offersStop ? [.stop, .keep, .removeIdle, .split] : [.keep, .removeIdle, .split]
    }
}

/// What the user chose.
public enum IdleChoice: Sendable, Equatable, CaseIterable {
    case keep
    case removeIdle
    case split
    /// Log the session ending when you left; only after a night away (spec automation D6).
    case stop
}

/// A choice, and the prompt it answers.
public struct IdleAnswer: Sendable, Equatable {
    public let promptID: IdlePrompt.ID
    public let choice: IdleChoice

    public init(promptID: IdlePrompt.ID, choice: IdleChoice) {
        self.promptID = promptID
        self.choice = choice
    }
}

/// The idle rules (spec schedule D10, D11).
public enum IdleRules {
    /// Idle since the last input, or since sleep began if that was earlier.
    public static func idleStart(lastInput: Date, sleepStart: Date?) -> Date {
        sleepStart.map { min($0, lastInput) } ?? lastInput
    }

    public static func shouldPrompt(idle: Duration, threshold: IdleThreshold) -> Bool {
        idle >= threshold.duration
    }

    /// Whether the prompt for `period` offers Stop (spec automation D6): the away time starts after the core
    /// window's end plus the evening nudge's grace on that day, or crosses midnight.
    public static func offersStop(_ period: IdlePeriod, window: CoreWindow, calendar: Calendar) -> Bool {
        let day = DayKey(period.start, calendar: calendar)
        if DayKey(period.end, calendar: calendar) != day { return true }
        guard let end = window.end.date(on: day, calendar: calendar) else { return false }
        return period.start >= end.addingTimeInterval(Double(EveningNudge.grace.wholeSeconds))
    }

    /// A second idle period before an answer covers both: from the first one's start.
    public static func merge(_ unanswered: IdlePeriod?, _ new: IdlePeriod) -> IdlePeriod {
        guard let unanswered else { return new }
        return IdlePeriod(start: min(unanswered.start, new.start), end: max(unanswered.end, new.end))
    }
}
