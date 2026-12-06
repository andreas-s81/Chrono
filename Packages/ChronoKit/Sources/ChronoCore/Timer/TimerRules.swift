import Foundation

/// The timer's rules as pure functions over an `ActiveSession` and an injected `now` (spec timer-core, NFR AR3).
///
/// Nothing is counted: active time is always the span so far minus the pauses, computed from saved timestamps
/// (D5, D6). A clock set backwards is clamped to the session's last boundary, so time never runs negative and no
/// pause starts before an earlier one ends.
public enum TimerRules {
    /// The shortest entry worth keeping (D9). Shorter sessions are refused on commit and discarded on a switch.
    public static let minimumCommittable: Duration = .minutes(1)

    /// Active time at `now`: the span so far minus every finished pause.
    public static func activeDuration(of session: ActiveSession, at now: Date) -> Duration {
        Duration.between(session.firstStartedAt, end(of: session, at: now)) - session.pauses.totalDuration
    }

    /// A new running session from `draft`, started at `now`.
    public static func start(_ draft: SessionDraft, at now: Date) -> ActiveSession {
        ActiveSession(title: draft.title, firstStartedAt: now, notes: draft.notes, tagIDs: draft.tagIDs)
    }

    /// Opens a pause at `now`. A paused session is returned unchanged.
    public static func pause(_ session: ActiveSession, at now: Date) -> ActiveSession {
        guard session.isRunning else { return session }
        var paused = session
        paused.pausedSince = effectiveNow(of: session, at: now)
        return paused
    }

    /// Closes the open pause at `now` as a `manual` pause; a zero-length one is dropped. A running session is
    /// returned unchanged.
    public static func resume(_ session: ActiveSession, at now: Date) -> ActiveSession {
        guard let pausedSince = session.pausedSince else { return session }
        var resumed = session
        resumed.pausedSince = nil
        let resumedAt = max(now, pausedSince)
        if resumedAt > pausedSince {
            resumed.pauses.append(Pause(startedAt: pausedSince, endedAt: resumedAt, kind: .manual))
        }
        return resumed
    }

    /// The entry the session becomes if committed at `now`, with `deduction` taken off its active time (the lunch
    /// rule). It ends at the open pause if paused (D1), otherwise at `now`. Its active time is truncated once to
    /// whole seconds, the value the clock shows (D6).
    public static func entry(
        of session: ActiveSession, at now: Date, deducting deduction: Duration = .zero
    ) throws(TimerError) -> TimeEntry {
        guard deduction >= .zero else { throw .invalidDeduction }
        let active = activeDuration(of: session, at: now)
        guard deduction <= active else { throw .deductionExceedsActiveTime }
        let committed = Duration.seconds((active - deduction).components.seconds)
        guard committed >= minimumCommittable else { throw .tooShort(minimum: minimumCommittable) }
        return TimeEntry(
            title: session.title, startedAt: session.firstStartedAt, endedAt: end(of: session, at: now),
            activeDuration: committed, notes: session.notes, tagIDs: session.tagIDs, pauses: session.pauses)
    }

    /// `now`, but never before the session's last boundary: a clock set backwards can't undo recorded time.
    /// What `entry` had counted by `moment`: the time since it started less the pauses until then, never more than
    /// its active time (a lunch deduction has no placed interval).
    public static func activeDuration(of entry: TimeEntry, upTo moment: Date) -> Duration {
        guard moment < entry.endedAt else { return entry.activeDuration }
        let paused = entry.pauses.reduce(Duration.zero) {
            $0 + .between(min($1.startedAt, moment), min($1.endedAt, moment))
        }
        let counted = Duration.between(entry.startedAt, moment) - paused
        return max(.zero, min(counted, entry.activeDuration))
    }

    static func effectiveNow(of session: ActiveSession, at now: Date) -> Date {
        max(now, session.lastBoundary)
    }

    /// Where the session's span ends at `now`: the open pause's start if paused, else the effective now.
    static func end(of session: ActiveSession, at now: Date) -> Date {
        session.pausedSince ?? effectiveNow(of: session, at: now)
    }
}
