import Foundation

/// Idle handling and hand-edited pauses on the current session (spec timer-core, D4, D7, D11).
extension TimerService {
    /// Drops the time from `idleStart` until now as an `idle` pause; the session keeps running. With `expecting`,
    /// only the session that started then (D11): an answer can't act on a session started after its question.
    public func removeIdle(
        from idleStart: Date, until returned: Date? = nil, expecting: Date? = nil
    ) async throws(TimerError) -> ActiveSession {
        await turn()
        defer { endTurn() }
        let session = try await current(expecting: expecting)
        let trimmed = try TimerRules.removeIdle(from: idleStart, until: returned, of: session, at: time.now)
        logger.notice("Removed idle time")
        return try await save(trimmed)
    }

    /// Commits the work before `idleStart` (unless under a minute) and starts an empty session at the return time
    /// (D7), which is now unless `returned` says earlier. `expecting` as for `removeIdle`.
    public func splitAtIdle(
        from idleStart: Date, resumingAt returned: Date? = nil, expecting: Date? = nil
    ) async throws(TimerError) -> (committed: TimeEntry?, next: ActiveSession) {
        await turn()
        defer { endTurn() }
        let session = try await current(expecting: expecting)
        let (committed, next) = try TimerRules.splitAtIdle(
            from: idleStart, resumingAt: returned, of: session, at: time.now)
        guard let committed else {
            logger.notice("Split at idle time; the part before it was too short to keep")
            return (nil, try await save(next))
        }
        try await persisting { try await store.commit(committed, thenStart: next) }
        log(committed: committed)
        return (committed, try await readBack(next))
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
        let now = time.now
        // A start moved earlier first, so a pause added before the old start fits; one moved later last, so the
        // pause edits still address the pauses the editor showed (spec session-start-edit D4).
        if let start = edit.startedAt, start < session.firstStartedAt {
            session = try TimerRules.movingStart(of: session, to: start, at: now)
        }
        session = try PauseEditing.applying(
            removed: edit.removedPauses, changed: edit.changedPauses, added: edit.addedPauses, to: session, at: now)
        if let start = edit.startedAt, start > session.firstStartedAt {
            session = try TimerRules.movingStart(of: session, to: start, at: now)
        }
        session.title = edit.draft.title
        session.tagIDs = edit.draft.tagIDs
        session.notes = edit.draft.notes
        logger.notice("Edited the session by hand")
        return try await save(session)
    }
}
