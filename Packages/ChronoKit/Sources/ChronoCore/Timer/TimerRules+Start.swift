import Foundation

extension TimerRules {
    /// The session with its start moved to `newStart` (spec session-start-edit D1, D2). Earlier or later by any
    /// distance, but not after `now` and, for a paused session, before the open pause. A pause wholly before the new
    /// start is dropped and one crossing it is clipped, as `PauseEditing.retiming` does for an entry; moving earlier
    /// changes no pause. The active time follows, being computed.
    public static func movingStart(
        of session: ActiveSession, to newStart: Date, at now: Date
    ) throws(TimerError) -> ActiveSession {
        guard newStart != session.firstStartedAt else { return session }
        guard newStart <= now else { throw .startInFuture }
        if let pausedSince = session.pausedSince, newStart >= pausedSince { throw .startAfterEnd }
        var moved = session
        moved.firstStartedAt = newStart
        moved.pauses = session.pauses.compactMap { pause in
            let start = max(pause.startedAt, newStart)
            guard pause.endedAt > start else { return nil }
            return Pause(id: pause.id, startedAt: start, endedAt: pause.endedAt, kind: pause.kind)
        }
        return moved
    }
}
