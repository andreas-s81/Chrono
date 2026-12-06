/// The single running or paused timer.
public protocol ActiveSessionStore: Sendable {
    func load() async throws -> ActiveSession?
    /// Creates or replaces the one session. Throws `.invalidEntry` or `.unknownTag`.
    func save(_ session: ActiveSession) async throws
    /// Removes the session, if any.
    func discard() async throws
    /// Inserts `entry` and removes the session in ONE transaction: either both happen or neither. The entries
    /// `entry` overlaps are cut back, split or deleted in the same transaction (`EntryTrimming`).
    /// Throws `.notFound` without a session, `.duplicateID`, `.invalidEntry` or `.unknownTag` for a bad entry.
    func commit(_ entry: TimeEntry) async throws
    /// Inserts `entry` and replaces the session with `next` in ONE transaction, so observers never see "no
    /// session" in between (spec timer-core, D2). Throws `.notFound` without a session, `.duplicateID`, `.invalidEntry`
    /// or `.unknownTag` for a bad entry or session, leaving everything unchanged.
    func commit(_ entry: TimeEntry, thenStart next: ActiveSession) async throws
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
