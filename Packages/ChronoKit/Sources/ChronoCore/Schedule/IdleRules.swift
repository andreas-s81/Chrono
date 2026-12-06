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

    public init(id: UUID = UUID(), period: IdlePeriod) {
        self.id = id
        self.period = period
    }
}

/// What the user chose.
public enum IdleChoice: Sendable, Equatable, CaseIterable {
    case keep
    case removeIdle
    case split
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

    /// A second idle period before an answer covers both: from the first one's start.
    public static func merge(_ unanswered: IdlePeriod?, _ new: IdlePeriod) -> IdlePeriod {
        guard let unanswered else { return new }
        return IdlePeriod(start: min(unanswered.start, new.start), end: max(unanswered.end, new.end))
    }
}
