import AppKit
import ChronoCore
import Synchronization

/// Unlock and wake (spec automation D2): `com.apple.screenIsUnlocked` from the distributed center, and the
/// workspace's wake and display-wake notifications. None needs a permission.
public final class WorkspaceSessionEventSource: SessionEventSource {
    /// Posted by the system when the screen is unlocked. It is not public API, so it is named here once.
    static let screenUnlocked = Notification.Name("com.apple.screenIsUnlocked")

    private let workspace: NotificationCenter
    private let distributed: NotificationCenter
    private let time: any TimeSource
    private let observations = Mutex(0)

    public convenience init(time: any TimeSource) {
        self.init(
            time: time, workspace: NSWorkspace.shared.notificationCenter,
            distributed: DistributedNotificationCenter.default())
    }

    /// The centers are injected so tests can post to private ones.
    init(time: any TimeSource, workspace: NotificationCenter, distributed: NotificationCenter) {
        self.time = time
        self.workspace = workspace
        self.distributed = distributed
    }

    /// How many streams are open; lets tests check that cancelled streams stop observing.
    var observationCount: Int { observations.withLock(\.self) }

    public func returns() -> AsyncStream<Date> {
        let (stream, continuation) = AsyncStream<Date>.makeStream()
        let time = time
        let observed: [(NotificationCenter, Notification.Name)] = [
            (distributed, Self.screenUnlocked), (workspace, NSWorkspace.didWakeNotification),
            (workspace, NSWorkspace.screensDidWakeNotification),
        ]
        let tokens = observed.map { center, name in
            (
                center,
                ReturnObserver(
                    center.addObserver(forName: name, object: nil, queue: nil) { _ in
                        continuation.yield(time.now)
                    })
            )
        }
        observations.withLock { $0 += 1 }
        continuation.onTermination = { [weak self] _ in
            for (center, token) in tokens { center.removeObserver(token.observer) }
            self?.observations.withLock { $0 -= 1 }
        }
        return stream
    }
}

/// An observer token from `NotificationCenter.addObserver`. It is only handed back to `removeObserver`, which may be
/// called from any thread, so moving it into the termination handler is safe: that is why it is `@unchecked Sendable`.
private struct ReturnObserver: @unchecked Sendable {
    let observer: any NSObjectProtocol

    init(_ observer: any NSObjectProtocol) {
        self.observer = observer
    }
}
