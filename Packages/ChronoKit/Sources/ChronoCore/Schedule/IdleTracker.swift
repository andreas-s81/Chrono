import Foundation

/// Turns idle readings and sleep into finished idle periods (spec schedule D10). Pure: the actor feeds it readings
/// and times; it never reads a clock.
public struct IdleTracker: Sendable {
    /// A newer input must be at least this much later than the one the idle stretch began with; readings jitter.
    private static let jitter: TimeInterval = 1

    private var idleSince: Date?
    private var sleepStart: Date?

    public init() {}

    /// Idle past the threshold and waiting for the user: poll quickly to notice the return.
    public var isIdle: Bool { idleSince != nil }

    /// One reading of the time since the last input. Returns the idle period once input is back.
    public mutating func poll(idle: Duration, at now: Date, threshold: IdleThreshold) -> IdlePeriod? {
        let lastInput = now.addingTimeInterval(-idle.timeInterval)
        if let start = idleSince {
            guard lastInput.timeIntervalSince(start) > Self.jitter else { return nil }
            idleSince = nil
            return IdlePeriod(start: start, end: lastInput)
        }
        if IdleRules.shouldPrompt(idle: idle, threshold: threshold) { idleSince = lastInput }
        return nil
    }

    public mutating func willSleep(at date: Date) {
        sleepStart = date
    }

    /// On wake: the stretch from the earlier of last input and sleep start, if it is long enough.
    public mutating func didWake(at date: Date, idle: Duration, threshold: IdleThreshold) -> IdlePeriod? {
        guard let slept = sleepStart else { return nil }
        sleepStart = nil
        let lastInput = date.addingTimeInterval(-idle.timeInterval)
        let start = min(idleSince ?? lastInput, IdleRules.idleStart(lastInput: lastInput, sleepStart: slept))
        let period = IdlePeriod(start: start, end: date)
        guard IdleRules.shouldPrompt(idle: period.duration, threshold: threshold) else { return nil }
        idleSince = nil
        return period
    }

    /// Forgets what it saw: the session it was watching changed.
    public mutating func reset() {
        idleSince = nil
        sleepStart = nil
    }
}

extension Duration {
    /// This duration in seconds, for `Date` arithmetic.
    fileprivate var timeInterval: TimeInterval { self / .seconds(1) }
}
