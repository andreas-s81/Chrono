import Foundation

/// A clock that starts at a chosen time and then runs on with `base`, so UI tests see the same weekday and minute
/// on every run while timers still tick (`-ChronoClockStart`, spec foundation "Testing Strategy").
public struct ShiftedTimeSource: TimeSource {
    private let base: any TimeSource
    private let offset: TimeInterval

    public init(startingAt start: Date, base: any TimeSource) {
        self.base = base
        offset = start.timeIntervalSince(base.now)
    }

    public var now: Date { base.now.addingTimeInterval(offset).atStoredMillisecond }
}
