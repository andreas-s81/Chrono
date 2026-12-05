import Foundation

/// Emits after the local day changes (midnight, or a time-zone or clock change), so views re-derive "today" and
/// "this week" without a timer (spec tags D5). `schedule` uses the same source.
public protocol DayChangeSource: Sendable {
    /// A new stream per caller; it ends when the caller stops iterating.
    func dayChanges() -> AsyncStream<Void>
}
