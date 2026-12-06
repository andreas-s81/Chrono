import Synchronization

/// An `IdleSource` a test scripts: set the idle time, send sleep and wake.
public final class FakeIdleSource: IdleSource {
    private struct State {
        var idle = Duration.zero
        var readCount = 0
        var listeners: [AsyncStream<SleepEvent>.Continuation] = []
    }

    private let state = Mutex(State())

    public init() {}

    /// How often the idle time was read; shows whether anything polls.
    public var readCount: Int { state.withLock(\.readCount) }

    public var listenerCount: Int { state.withLock(\.listeners.count) }

    public func setIdle(_ idle: Duration) {
        state.withLock { $0.idle = idle }
    }

    public func secondsSinceLastInput() -> Duration {
        state.withLock { state in
            state.readCount += 1
            return state.idle
        }
    }

    public func sleepEvents() -> AsyncStream<SleepEvent> {
        let (stream, continuation) = AsyncStream<SleepEvent>.makeStream()
        state.withLock { $0.listeners.append(continuation) }
        return stream
    }

    public func send(_ event: SleepEvent) {
        for listener in state.withLock(\.listeners) { listener.yield(event) }
    }
}
