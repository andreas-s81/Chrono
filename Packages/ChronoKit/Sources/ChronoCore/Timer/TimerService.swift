import Foundation
import os

/// The one entry point that changes the active session (spec timer-core). Every command loads the session, applies
/// a `TimerRules` function and saves the result before returning (NFR QA4). The actor serialises commands from the
/// main window and the menu bar. It keeps no copy of the session: screens read it from `ActiveSessionStore.observe()`.
public actor TimerService {
    let store: any ActiveSessionStore
    let time: any TimeSource
    let logger = LogCategory.timer.logger

    public init(activeSession: any ActiveSessionStore, time: any TimeSource) {
        self.store = activeSession
        self.time = time
    }

    /// Starts a new session from `draft`. A session that already exists is committed first, in the same
    /// transaction, or discarded if it is too short to keep (D2).
    public func start(_ draft: SessionDraft) async throws(TimerError) -> ActiveSession {
        let now = time.now
        return try await switchTo(TimerRules.start(draft, at: now), at: now)
    }

    /// Starts a new session that continues `entry`: its title and tags, from now. Switches like `start`.
    public func resume(entry: TimeEntry) async throws(TimerError) -> ActiveSession {
        let now = time.now
        return try await switchTo(TimerRules.resuming(entry, at: now), at: now)
    }

    /// Pauses the session. Pausing a paused session writes nothing.
    public func pause() async throws(TimerError) -> ActiveSession {
        let session = try await current()
        guard session.isRunning else { return session }
        logger.notice("Paused after \(session.pauses.count, privacy: .public) earlier pauses")
        return try await save(TimerRules.pause(session, at: time.now))
    }

    /// Resumes the session. Resuming a running session writes nothing.
    public func resume() async throws(TimerError) -> ActiveSession {
        let session = try await current()
        guard !session.isRunning else { return session }
        logger.notice("Resumed")
        return try await save(TimerRules.resume(session, at: time.now))
    }

    /// Pauses a running session or resumes a paused one.
    public func toggle() async throws(TimerError) -> ActiveSession {
        try await current().isRunning ? try await pause() : try await resume()
    }

    /// Replaces the session's title, tags and notes; its timing stays.
    public func updateDraft(_ draft: SessionDraft) async throws(TimerError) -> ActiveSession {
        var session = try await current()
        session.title = draft.title
        session.tagIDs = draft.tagIDs
        session.notes = draft.notes
        return try await save(session)
    }

    /// Turns the session into an entry with `deduction` taken off (the lunch rule) and clears it.
    public func commit(deducting deduction: Duration = .zero) async throws(TimerError) -> TimeEntry {
        let entry = try validated(try TimerRules.entry(of: try await current(), at: time.now, deducting: deduction))
        try await persisting { try await store.commit(entry) }
        log(committed: entry)
        return entry
    }

    /// Removes the session without keeping anything.
    public func discard() async throws(TimerError) {
        _ = try await current()
        try await persisting { try await store.discard() }
        logger.notice("Discarded the session")
    }

    // MARK: - Shared with the idle and pause extensions

    /// The current session, or `.noActiveSession`.
    func current() async throws(TimerError) -> ActiveSession {
        guard let session = try await persisting({ try await store.load() }) else { throw .noActiveSession }
        return session
    }

    /// Validates and saves `session`, returning what was stored.
    func save(_ session: ActiveSession) async throws(TimerError) -> ActiveSession {
        let session = try validated(session)
        try await persisting { try await store.save(session) }
        return session
    }

    /// Makes `next` the session. An existing one is committed with it atomically, or replaced if too short (D2).
    func switchTo(_ next: ActiveSession, at now: Date) async throws(TimerError) -> ActiveSession {
        let next = try validated(next)
        guard let previous = try await persisting({ try await store.load() }) else {
            logger.notice("Started a session")
            return try await save(next)
        }
        do {
            let entry = try validated(try TimerRules.entry(of: previous, at: now))
            try await persisting { try await store.commit(entry, thenStart: next) }
            log(committed: entry)
        } catch .tooShort {
            logger.notice("Replaced a session too short to keep")
            return try await save(next)
        }
        return next
    }

    /// Runs a store call and turns its error into `.persistence`.
    func persisting<T>(_ operation: () async throws -> T) async throws(TimerError) -> T {
        do {
            return try await operation()
        } catch let error as PersistenceError {
            logger.error("Store failed: \(String(describing: error), privacy: .private)")
            throw .persistence(error)
        } catch {
            logger.error("Store failed: \(String(describing: error), privacy: .private)")
            throw .persistence(.storageUnavailable(path: "", underlying: String(describing: error)))
        }
    }

    func log(committed entry: TimeEntry) {
        let seconds = entry.activeDuration.components.seconds
        logger.notice("Committed \(seconds, privacy: .public) s with \(entry.pauses.count, privacy: .public) pauses")
    }

    private func validated(_ session: ActiveSession) throws(TimerError) -> ActiveSession {
        do { return try ActiveSessionRules.validate(session) } catch { throw .persistence(error) }
    }

    private func validated(_ entry: TimeEntry) throws(TimerError) -> TimeEntry {
        do { return try EntryRules.validate(entry) } catch { throw .persistence(error) }
    }
}
