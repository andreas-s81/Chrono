import Foundation

/// Idle handling and hand-edited pauses on the current session (spec timer-core, D4, D7, D11).
extension TimerService {
    /// Drops the time from `idleStart` until now as an `idle` pause; the session keeps running.
    public func removeIdle(from idleStart: Date, until returned: Date? = nil) async throws(TimerError)
        -> ActiveSession
    {
        await turn()
        defer { endTurn() }
        let session = try await current()
        let trimmed = try TimerRules.removeIdle(from: idleStart, until: returned, of: session, at: time.now)
        logger.notice("Removed idle time")
        return try await save(trimmed)
    }

    /// Commits the work before `idleStart` (unless under a minute) and starts an empty session at the return time
    /// (D7), which is now unless `returned` says earlier.
    public func splitAtIdle(
        from idleStart: Date, resumingAt returned: Date? = nil
    ) async throws(TimerError) -> (committed: TimeEntry?, next: ActiveSession) {
        await turn()
        defer { endTurn() }
        let session = try await current()
        let (committed, next) = try TimerRules.splitAtIdle(
            from: idleStart, resumingAt: returned, of: session, at: time.now)
        guard let committed else {
            logger.notice("Split at idle time; the part before it was too short to keep")
            return (nil, try await save(next))
        }
        try await persisting { try await store.commit(committed, thenStart: next) }
        log(committed: committed)
        return (committed, next)
    }

    /// Adds a finished `manual` pause covering `interval`.
    public func addPause(_ interval: DateInterval) async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        let session = try await current()
        return try await save(try PauseEditing.adding(interval, to: session, at: time.now))
    }

    /// Moves one of the session's finished pauses.
    public func updatePause(id: Pause.ID, to interval: DateInterval) async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        let session = try await current()
        return try await save(try PauseEditing.updating(id, to: interval, in: session, at: time.now))
    }

    /// Deletes one of the session's finished pauses.
    public func removePause(id: Pause.ID) async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        let session = try await current()
        return try await save(try PauseEditing.removing(id, from: session))
    }

    /// The editor's Save for the current session: everything at once, or nothing (spec timer-core "Naming the
    /// session").
    public func apply(_ edit: SessionEdit) async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        var session = try await current(expecting: edit.session)
        for id in edit.removedPauses {
            session = try PauseEditing.removing(id, from: session)
        }
        for pause in edit.changedPauses {
            let interval = DateInterval(start: pause.startedAt, end: max(pause.startedAt, pause.endedAt))
            session = try PauseEditing.updating(pause.id, to: interval, in: session, at: time.now)
        }
        for interval in edit.addedPauses {
            session = try PauseEditing.adding(interval, to: session, at: time.now)
        }
        session.title = edit.draft.title
        session.tagIDs = edit.draft.tagIDs
        session.notes = edit.draft.notes
        logger.notice("Edited the session by hand")
        return try await save(session)
    }
}
