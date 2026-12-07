import Foundation
import Synchronization

/// A `SessionEventSource` for tests and previews: you come back when the test calls `send(_:)`.
public final class ManualSessionEventSource: SessionEventSource {
    private let subscribers = Mutex<[UUID: AsyncStream<Date>.Continuation]>([:])

    public init() {}

    /// How many streams are open.
    public var subscriberCount: Int { subscribers.withLock(\.count) }

    public func returns() -> AsyncStream<Date> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<Date>.makeStream()
        subscribers.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            _ = self?.subscribers.withLock { $0.removeValue(forKey: id) }
        }
        return stream
    }

    /// Tells every open stream that you came back at `date`.
    public func send(_ date: Date) {
        for continuation in subscribers.withLock({ Array($0.values) }) { continuation.yield(date) }
    }
}
