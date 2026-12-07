import Synchronization

/// A `ReminderCenter` that records what it was asked to do: for tests, previews and the in-memory app, which never
/// shows a notification or a permission prompt.
public final class FakeReminderCenter: ReminderCenter {
    private struct State {
        var authorization: ReminderAuthorization
        var grantsOnRequest = true
        var requestCount = 0
        var planned: [PlannedReminder] = []
        var replaceCount = 0
        var shown: [IdlePrompt] = []
        var withdrawCount = 0
        var listeners: [AsyncStream<IdleAnswer>.Continuation] = []
    }

    private let state: Mutex<State>

    public init(authorization: ReminderAuthorization = .notDetermined, grantsOnRequest: Bool = true) {
        state = Mutex(State(authorization: authorization, grantsOnRequest: grantsOnRequest))
    }

    public var requestCount: Int { state.withLock(\.requestCount) }
    public var planned: [PlannedReminder] { state.withLock(\.planned) }
    public var replaceCount: Int { state.withLock(\.replaceCount) }
    public var shownPrompts: [IdlePrompt] { state.withLock(\.shown) }
    public var withdrawCount: Int { state.withLock(\.withdrawCount) }

    public func authorization() async -> ReminderAuthorization {
        state.withLock(\.authorization)
    }

    public func requestAuthorization() async -> ReminderAuthorization {
        state.withLock { state in
            state.requestCount += 1
            if state.authorization == .notDetermined {
                state.authorization = state.grantsOnRequest ? .authorized : .denied
            }
            return state.authorization
        }
    }

    public func replacePlanned(with reminders: [PlannedReminder]) async {
        state.withLock { state in
            state.planned = reminders
            state.replaceCount += 1
        }
    }

    public func showIdlePrompt(_ prompt: IdlePrompt) async {
        state.withLock { $0.shown.append(prompt) }
    }

    public func withdrawIdlePrompt() async {
        state.withLock { $0.withdrawCount += 1 }
    }

    public func idleAnswers() -> AsyncStream<IdleAnswer> {
        let (stream, continuation) = AsyncStream<IdleAnswer>.makeStream()
        state.withLock { $0.listeners.append(continuation) }
        return stream
    }

    /// How many answer streams were opened.
    public var listenerCount: Int { state.withLock(\.listeners.count) }

    /// Acts as if the user changed the permission in System Settings.
    public func setAuthorization(_ authorization: ReminderAuthorization) {
        state.withLock { $0.authorization = authorization }
    }

    /// Acts as if the user chose on the notification.
    public func send(_ answer: IdleAnswer) {
        for listener in state.withLock(\.listeners) { listener.yield(answer) }
    }
}
