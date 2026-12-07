import Synchronization

/// A `NudgeCenter` that records what it was asked to do: for tests, previews and the in-memory app, which never
/// shows a notification.
public final class FakeNudgeCenter: NudgeCenter {
    private struct State {
        var morningShown = 0
        var morningWithdrawn = 0
        var evening: PlannedNudge?
        var eveningReplaceCount = 0
        var refused: [RefusedCommand] = []
        var listeners: [AsyncStream<NudgeAnswer>.Continuation] = []
    }

    private let state = Mutex(State())

    public init() {}

    public var morningShownCount: Int { state.withLock(\.morningShown) }
    public var morningWithdrawnCount: Int { state.withLock(\.morningWithdrawn) }
    public var evening: PlannedNudge? { state.withLock(\.evening) }
    public var eveningReplaceCount: Int { state.withLock(\.eveningReplaceCount) }
    public var refused: [RefusedCommand] { state.withLock(\.refused) }
    /// How many answer streams were opened.
    public var listenerCount: Int { state.withLock(\.listeners.count) }

    public func showMorningNudge() async {
        state.withLock { $0.morningShown += 1 }
    }

    public func withdrawMorningNudge() async {
        state.withLock { $0.morningWithdrawn += 1 }
    }

    public func replaceEveningNudge(with nudge: PlannedNudge?) async {
        state.withLock { state in
            state.evening = nudge
            state.eveningReplaceCount += 1
        }
    }

    public func reportRefused(_ refusal: RefusedCommand) async {
        state.withLock { $0.refused.append(refusal) }
    }

    public func answers() -> AsyncStream<NudgeAnswer> {
        let (stream, continuation) = AsyncStream<NudgeAnswer>.makeStream()
        state.withLock { $0.listeners.append(continuation) }
        return stream
    }

    /// Acts as if the user chose on the notification.
    public func send(_ answer: NudgeAnswer) {
        for listener in state.withLock(\.listeners) { listener.yield(answer) }
    }
}
