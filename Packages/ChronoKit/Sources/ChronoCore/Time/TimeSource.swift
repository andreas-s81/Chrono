import Foundation

/// The single way domain code reads the current time.
///
/// Inject a `TimeSource` instead of calling `Date.now`, so tests can use a fixed clock.
public protocol TimeSource: Sendable {
    var now: Date { get }
}

/// The production `TimeSource`: the only place in Chrono allowed to read the system clock. Its times sit at the
/// millisecond the stores keep them to (spec timer-core D6).
public struct SystemTimeSource: TimeSource {
    public init() {}

    public var now: Date { Date.now.atStoredMillisecond }
}
