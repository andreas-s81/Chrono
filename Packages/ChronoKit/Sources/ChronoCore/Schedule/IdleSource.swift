import Foundation

/// The Mac going to sleep or waking, with when.
public enum SleepEvent: Sendable, Equatable {
    case willSleep(Date)
    case didWake(Date)
}

/// How long the user has done nothing, and sleep and wake (spec schedule D10).
public protocol IdleSource: Sendable {
    func secondsSinceLastInput() -> Duration
    func sleepEvents() -> AsyncStream<SleepEvent>
}
