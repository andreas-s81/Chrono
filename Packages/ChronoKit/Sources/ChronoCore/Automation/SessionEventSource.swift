import Foundation

/// The moments you come back to the Mac: the screen unlocked, the Mac or its display woke (spec automation D2).
/// The launch itself is not an event: `NudgeAutomation` checks once when it starts.
public protocol SessionEventSource: Sendable {
    /// The time of each return.
    func returns() -> AsyncStream<Date>
}
