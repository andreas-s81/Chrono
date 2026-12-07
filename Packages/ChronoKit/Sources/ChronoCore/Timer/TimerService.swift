import Foundation
import os

/// The one entry point that changes the active session (spec timer-core). Every command loads the session, applies
/// a `TimerRules` function and saves the result before returning (NFR QA4). The actor serialises commands from the
/// main window and the menu bar. It keeps no copy of the session: screens read it from `ActiveSessionStore.observe()`.
public actor TimerService {
    let store: any ActiveSessionStore
    let time: any TimeSource
    let logger = LogCategory.timer.logger
    /// See `TimerService+Turns.swift`.
    var isBusy = false
    var waiting: [CheckedContinuation<Void, Never>] = []

    public init(activeSession: any ActiveSessionStore, time: any TimeSource) {
        self.store = activeSession
        self.time = time
    }

    /// Starts a new session from `draft`. A session that already exists is committed first, with `deduction` taken
    /// off (an automatic lunch deduction, spec schedule D34), in the same transaction, or discarded if it is too short
    /// to keep (D2).
    public func start(_ draft: SessionDraft, deducting deduction: Duration = .zero) async throws(TimerError)
        -> ActiveSession
    {
        await turn()
        defer { endTurn() }
        let now = time.now
        return try await switchTo(TimerRules.start(draft, at: now), at: now, deducting: deduction)
    }

    /// Starts a new session that continues `entry`: its title and tags, from now. Switches like `start`.
    public func resume(entry: TimeEntry) async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        let now = time.now
        return try await switchTo(TimerRules.resuming(entry, at: now), at: now)
    }

    /// Pauses the session. Pausing a paused session writes nothing.
    public func pause() async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        return try await pausing(try await current())
    }

    /// Resumes the session. Resuming a running session writes nothing.
    public func resume() async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        return try await resuming(try await current())
    }

    /// Pauses a running session or resumes a paused one.
    public func toggle() async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        let session = try await current()
        return session.isRunning ? try await pausing(session) : try await resuming(session)
    }

    /// Replaces the session's title, tags and notes; its timing stays. `expecting` is the `firstStartedAt` of the
    /// session the text was typed for.
    public func updateDraft(_ draft: SessionDraft, expecting: Date? = nil) async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        var session = try await current(expecting: expecting)
        session.title = draft.title
        session.tagIDs = draft.tagIDs
        session.notes = draft.notes
        return try await save(session)
    }

    /// Moves the session's start (spec session-start-edit). The new `firstStartedAt` is the session's new name, so
    /// `expecting` is the old one and every older token is refused afterwards.
    public func moveStart(to start: Date, expecting: Date? = nil) async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        let session = try await current(expecting: expecting)
        let moved = try TimerRules.movingStart(of: session, to: start, at: time.now)
        logger.notice("Moved the start from \(session.firstStartedAt, privacy: .public) to \(start, privacy: .public)")
        return try await save(moved)
    }

    /// Turns the session into an entry with `deduction` taken off (the lunch rule) and clears it. With `end`, the entry
    /// ends then instead of now (`TimerRules.ended`; spec automation D6).
    public func commit(
        endingAt end: Date? = nil, deducting deduction: Duration = .zero, expecting: Date? = nil
    ) async throws(TimerError) -> TimeEntry {
        await turn()
        defer { endTurn() }
        let session = try await current(expecting: expecting)
        let now = time.now
        let made =
            if let end {
                try TimerRules.entry(of: session, endingAt: end, at: now, deducting: deduction)
            } else {
                try TimerRules.entry(of: session, at: now, deducting: deduction)
            }
        let entry = try validated(made)
        try await persisting { try await store.commit(entry) }
        if let end { logger.notice("Ended the session at \(end, privacy: .public)") }
        log(committed: entry)
        return entry
    }

    /// Removes the session without keeping anything.
    public func discard(expecting: Date? = nil) async throws(TimerError) {
        await turn()
        defer { endTurn() }
        _ = try await current(expecting: expecting)
        try await persisting { try await store.discard() }
        logger.notice("Discarded the session")
    }

    private func pausing(_ session: ActiveSession) async throws(TimerError) -> ActiveSession {
        guard session.isRunning else { return session }
        logger.notice("Paused after \(session.pauses.count, privacy: .public) earlier pauses")
        return try await save(TimerRules.pause(session, at: time.now))
    }

    private func resuming(_ session: ActiveSession) async throws(TimerError) -> ActiveSession {
        guard !session.isRunning else { return session }
        logger.notice("Resumed")
        return try await save(TimerRules.resume(session, at: time.now))
    }

    // MARK: - Shared with the idle and pause extensions

    /// The current session, or `.noActiveSession`.
    func current() async throws(TimerError) -> ActiveSession {
        guard let session = try await persisting({ try await store.load() }) else { throw .noActiveSession }
        return session
    }

    /// The current session; with `expecting`, only the session that started then.
    func current(expecting: Date?) async throws(TimerError) -> ActiveSession {
        guard let expecting else { return try await current() }
        let session = try await persisting { try await store.load() }
        guard let session, session.firstStartedAt == expecting else { throw .sessionChanged }
        return session
    }

    /// Validates and saves `session`, returning what was stored.
    func save(_ session: ActiveSession) async throws(TimerError) -> ActiveSession {
        let session = try validated(session)
        try await persisting { try await store.save(session) }
        return try await readBack(session)
    }

    /// The session as the store reads it back, to the last bit: what an observation delivers next, so a screen holding
    /// the returned value matches it (spec timer-core D6). `saved` if the store holds none.
    func readBack(_ saved: ActiveSession) async throws(TimerError) -> ActiveSession {
        try await persisting { try await store.load() } ?? saved
    }

    /// Makes `next` the session. An existing one is committed with it atomically, or replaced if too short (D2).
    func switchTo(_ next: ActiveSession, at now: Date, deducting deduction: Duration = .zero) async throws(TimerError)
        -> ActiveSession
    {
        let next = try validated(next)
        guard let previous = try await persisting({ try await store.load() }) else {
            logger.notice("Started a session")
            return try await save(next)
        }
        do {
            let entry = try validated(try TimerRules.entry(of: previous, at: now, deducting: deduction))
            try await persisting { try await store.commit(entry, thenStart: next) }
            log(committed: entry)
        } catch .tooShort {
            logger.notice("Replaced a session too short to keep")
            return try await save(next)
        }
        return try await readBack(next)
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
