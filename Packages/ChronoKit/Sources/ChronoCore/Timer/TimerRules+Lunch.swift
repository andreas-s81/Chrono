import Foundation

/// A lunch deduction is a pause in the entry (spec schedule D9, tracker D8).
extension TimerRules {
    /// `session` with `lunch` added as a manual pause. Pauses it overlaps become part of it, so time already paused
    /// is not taken off twice. A lunch outside the span (up to `now`) is refused.
    static func adding(_ lunch: Pause, to session: ActiveSession, at now: Date) throws(TimerError) -> ActiveSession {
        guard lunch.startedAt >= session.firstStartedAt, lunch.endedAt <= end(of: session, at: now) else {
            throw .invalidPause(.pauseOutsideSpan)
        }
        var merged = Pause(id: lunch.id, startedAt: lunch.startedAt, endedAt: lunch.endedAt, kind: .manual)
        var others: [Pause] = []
        for pause in session.pauses {
            if pause.endedAt > lunch.startedAt && pause.startedAt < lunch.endedAt {
                merged.startedAt = min(merged.startedAt, pause.startedAt)
                merged.endedAt = max(merged.endedAt, pause.endedAt)
            } else {
                others.append(pause)
            }
        }
        var added = session
        added.pauses = (others + [merged]).sorted { $0.startedAt < $1.startedAt }
        return added
    }
}
