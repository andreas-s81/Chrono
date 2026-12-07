import Foundation

/// A `DayChangeSource` for tests and previews: a day changes when the test calls `send()`.
public final class ManualDayChangeSource: DayChangeSource {
    private let changes = Broadcast<Void>()

    public init() {}

    /// How many streams are open; lets tests check that cancelled streams clean up.
    public var subscriberCount: Int { changes.count }

    public func dayChanges() -> AsyncStream<Void> {
        changes.stream()
    }

    /// Tells every open stream that the day changed.
    public func send() {
        changes.yield(())
    }
}
