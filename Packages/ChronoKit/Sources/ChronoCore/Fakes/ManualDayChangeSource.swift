import Foundation
import Synchronization

/// A `DayChangeSource` for tests and previews: a day changes when the test calls `send()`.
public final class ManualDayChangeSource: DayChangeSource {
    private let subscribers = Mutex<[UUID: AsyncStream<Void>.Continuation]>([:])

    public init() {}

    /// How many streams are open; lets tests check that cancelled streams clean up.
    public var subscriberCount: Int { subscribers.withLock(\.count) }

    public func dayChanges() -> AsyncStream<Void> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        subscribers.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            _ = self?.subscribers.withLock { $0.removeValue(forKey: id) }
        }
        return stream
    }

    /// Tells every open stream that the day changed.
    public func send() {
        for continuation in subscribers.withLock({ Array($0.values) }) { continuation.yield() }
    }
}
