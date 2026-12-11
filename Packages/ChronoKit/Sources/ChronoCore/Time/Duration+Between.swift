import Foundation

extension Duration {
    /// The signed time from `start` to `end`, rounded to the nearest millisecond.
    ///
    /// This is the one place in Chrono that turns two `Date`s into a `Duration` (spec timer-core, NFR MN3).
    /// Dates are stored at millisecond precision, so rounding (not truncating) removes the floating-point noise of
    /// `TimeInterval` without ever losing a stored millisecond.
    public static func between(_ start: Date, _ end: Date) -> Duration {
        let exact = Duration.seconds(end.timeIntervalSince(start))
        let milliseconds = (exact / Duration.milliseconds(1)).rounded(.toNearestOrAwayFromZero)
        return .milliseconds(Int64(milliseconds))
    }

    /// This duration in seconds, for `Date` arithmetic.
    var timeInterval: TimeInterval { self / .seconds(1) }
}
