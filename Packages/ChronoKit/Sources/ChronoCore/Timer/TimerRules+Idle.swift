import Foundation

/// Idle handling and resuming a past entry (spec timer-core, D4, D7). `schedule` detects idle time and asks the
/// user; these rules only change the session.
extension TimerRules {
    /// Drops the idle time from `idleStart` until the user returned (`now` by default) as an `idle` pause; the
    /// session keeps running. The start is clamped to the last boundary and the end to `now`; an empty stretch adds
    /// nothing.
    public static func removeIdle(
        from idleStart: Date, until returned: Date? = nil, of session: ActiveSession, at now: Date
    ) throws(TimerError) -> ActiveSession {
        guard session.isRunning else { throw .notRunning }
        let start = max(idleStart, session.lastBoundary)
        let end = min(returned ?? now, effectiveNow(of: session, at: now))
        guard end > start else { return session }
        var trimmed = session
        trimmed.pauses.append(Pause(startedAt: start, endedAt: end, kind: .idle))
        return trimmed
    }

    /// Ends the session where the idle time began and starts a new, empty one at the return time (D7), which is
    /// `now` unless `returned` says earlier, and never before the cut. The part before the idle time becomes an entry
    /// unless it is shorter than `minimumCommittable`, in which case it is dropped.
    public static func splitAtIdle(
        from idleStart: Date, resumingAt returned: Date? = nil, of session: ActiveSession, at now: Date
    ) throws(TimerError) -> (committed: TimeEntry?, next: ActiveSession) {
        guard session.isRunning else { throw .notRunning }
        let cut = min(max(idleStart, session.lastBoundary), effectiveNow(of: session, at: now))
        let next = start(SessionDraft(), at: max(min(returned ?? now, now), cut))
        do {
            return (try entry(of: pause(session, at: cut), at: cut), next)
        } catch .tooShort {
            return (nil, next)
        }
    }

    /// A new session that continues `entry`'s work from `now`: same title and tags, no notes, no pauses.
    public static func resuming(_ entry: TimeEntry, at now: Date) -> ActiveSession {
        start(SessionDraft(title: entry.title, tagIDs: entry.tagIDs), at: now)
    }
}
