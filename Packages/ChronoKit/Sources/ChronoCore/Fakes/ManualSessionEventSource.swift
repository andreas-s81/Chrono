import Foundation

/// A `SessionEventSource` for tests and previews: you come back when the test calls `send(_:)`.
public final class ManualSessionEventSource: SessionEventSource {
    private let events = Broadcast<Date>()

    public init() {}

    /// How many streams are open.
    public var subscriberCount: Int { events.count }

    public func returns() -> AsyncStream<Date> {
        events.stream()
    }

    /// Tells every open stream that you came back at `date`.
    public func send(_ date: Date) {
        events.yield(date)
    }
}
