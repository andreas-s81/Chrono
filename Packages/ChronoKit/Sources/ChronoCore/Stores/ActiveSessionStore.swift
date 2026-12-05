/// The single running or paused timer.
public protocol ActiveSessionStore: Sendable {
    func load() async throws -> ActiveSession?
    /// Creates or replaces the one session. Throws `.invalidEntry` or `.unknownTag`.
    func save(_ session: ActiveSession) async throws
    /// Removes the session, if any.
    func discard() async throws
    /// Inserts `entry` and removes the session in ONE transaction: either both happen or neither.
    /// Throws `.notFound` without a session, `.invalidEntry` or `.unknownTag` for a bad entry.
    func commit(_ entry: TimeEntry) async throws
    /// Emits the current session (or `nil`) immediately, then after every change.
    func observe() -> AsyncThrowingStream<ActiveSession?, any Error>
}

/// Shared rules every `ActiveSessionStore` applies.
public enum ActiveSessionRules {
    /// Validates `session`, translating the reason into `PersistenceError.invalidEntry`.
    public static func validate(_ session: ActiveSession) throws(PersistenceError) -> ActiveSession {
        do { return try session.validated() } catch { throw .invalidEntry(error) }
    }
}
