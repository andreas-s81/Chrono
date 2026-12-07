import Foundation

/// Ending a session earlier than now: for "Stop at 18:30" after a night away (spec automation D6).
extension TimerRules {
    /// The session as if it had been paused at `end`. Pauses after `end` are dropped and one crossing it is clipped,
    /// as `PauseEditing.retiming` does for an entry. An `end` past the span's end (now, or the open pause) is clamped
    /// to it; an `end` before the start is refused.
    public static func ended(_ session: ActiveSession, at end: Date, now: Date) throws(TimerError) -> ActiveSession {
        guard end >= session.firstStartedAt else { throw .invalidEntry(.endBeforeStart) }
        let cut = min(end, self.end(of: session, at: now))
        var ended = session
        ended.pauses = session.pauses.compactMap { pause in
            let clippedEnd = min(pause.endedAt, cut)
            guard clippedEnd > pause.startedAt else { return nil }
            return Pause(id: pause.id, startedAt: pause.startedAt, endedAt: clippedEnd, kind: pause.kind)
        }
        ended.pausedSince = cut
        return ended
    }

    /// The entry the session becomes if it ends at `end` (see `ended`), with `deduction` taken off as `entry` does.
    public static func entry(
        of session: ActiveSession, endingAt end: Date, at now: Date, deducting deduction: Duration = .zero
    ) throws(TimerError) -> TimeEntry {
        let ended = try ended(session, at: end, now: now)
        return try entry(of: ended, at: now, deducting: deduction)
    }
}
