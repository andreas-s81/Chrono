import ChronoCore
import Foundation
import Synchronization

/// The Mac's day changes: `.NSCalendarDayChanged` (midnight, clock changes) and `.NSSystemTimeZoneDidChange`,
/// merged into one stream (spec tags D5).
public final class SystemDayChangeSource: DayChangeSource {
    private static let names: [Notification.Name] = [.NSCalendarDayChanged, .NSSystemTimeZoneDidChange]

    private let center: NotificationCenter
    private let observations = Mutex(0)

    /// `center` is injected so tests can post to a private one.
    public init(center: NotificationCenter = .default) {
        self.center = center
    }

    /// How many streams are open; lets tests check that cancelled streams stop observing.
    public var observationCount: Int { observations.withLock(\.self) }

    public func dayChanges() -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        let tokens = Self.names.map { name in
            ObserverToken(center.addObserver(forName: name, object: nil, queue: nil) { _ in continuation.yield() })
        }
        observations.withLock { $0 += 1 }
        continuation.onTermination = { [center, weak self] _ in
            for token in tokens { center.removeObserver(token.observer) }
            self?.observations.withLock { $0 -= 1 }
        }
        return stream
    }
}

/// An observer token from `NotificationCenter.addObserver`. It is only handed back to `removeObserver`, which
/// may be called from any thread, so moving it into the termination handler is safe.
private struct ObserverToken: @unchecked Sendable {
    let observer: any NSObjectProtocol

    init(_ observer: any NSObjectProtocol) {
        self.observer = observer
    }
}
