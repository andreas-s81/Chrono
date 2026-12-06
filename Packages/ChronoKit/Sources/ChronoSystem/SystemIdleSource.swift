import AppKit
import ChronoCore
import CoreGraphics
import Synchronization

/// The Mac's idle time and sleep (spec schedule D10): the time since the last keyboard, mouse or trackpad event,
/// which needs no permission, and `NSWorkspace`'s sleep and wake notifications.
public final class SystemIdleSource: IdleSource {
    private let center: NotificationCenter
    private let time: any TimeSource
    private let readIdle: @Sendable () -> TimeInterval
    private let observations = Mutex(0)

    public convenience init(time: any TimeSource) {
        self.init(time: time, center: NSWorkspace.shared.notificationCenter, readIdle: Self.hardwareIdle)
    }

    /// `center` and `readIdle` are injected so tests can script them.
    init(time: any TimeSource, center: NotificationCenter, readIdle: @escaping @Sendable () -> TimeInterval) {
        self.time = time
        self.center = center
        self.readIdle = readIdle
    }

    /// How many streams are open; lets tests check that cancelled streams stop observing.
    var observationCount: Int { observations.withLock(\.self) }

    public func secondsSinceLastInput() -> Duration {
        .seconds(max(readIdle(), 0))
    }

    public func sleepEvents() -> AsyncStream<SleepEvent> {
        let (stream, continuation) = AsyncStream<SleepEvent>.makeStream()
        let time = time
        let tokens = [
            SleepObserver(
                center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: nil) { _ in
                    continuation.yield(.willSleep(time.now))
                }),
            SleepObserver(
                center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: nil) { _ in
                    continuation.yield(.didWake(time.now))
                }),
        ]
        observations.withLock { $0 += 1 }
        continuation.onTermination = { [center, weak self] _ in
            for token in tokens { center.removeObserver(token.observer) }
            self?.observations.withLock { $0 -= 1 }
        }
        return stream
    }

    /// Seconds since any input event reached the Mac.
    private static let hardwareIdle: @Sendable () -> TimeInterval = {
        // `kCGAnyInputEventType`, which Swift doesn't import: every bit set.
        guard let anyInput = CGEventType(rawValue: .max) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: anyInput)
    }
}

/// An observer token from `NotificationCenter.addObserver`. It is only handed back to `removeObserver`, which may be
/// called from any thread, so moving it into the termination handler is safe: that is why it is `@unchecked Sendable`.
private struct SleepObserver: @unchecked Sendable {
    let observer: any NSObjectProtocol

    init(_ observer: any NSObjectProtocol) {
        self.observer = observer
    }
}
