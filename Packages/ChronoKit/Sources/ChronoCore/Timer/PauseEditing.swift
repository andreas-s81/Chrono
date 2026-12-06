import Foundation

/// Adding, editing and deleting pauses by hand, on the current session and on committed entries (spec timer-core,
/// D11). Pure: each function returns a new, validated value or throws, and the caller saves it.
///
/// A session's active time is always computed, so it follows by itself. An entry's active time changes by exactly
/// the change in its paused time: whatever the span holds that is neither a pause nor active (a lunch deduction,
/// a v1 entry's unplaced pauses) stays as it was.
public enum PauseEditing {
    // MARK: - Entries

    /// Adds a `manual` pause covering `interval`.
    public static func adding(_ interval: DateInterval, to entry: TimeEntry) throws(TimerError) -> TimeEntry {
        try replacingPauses(of: entry, with: entry.pauses + [Pause(interval)])
    }

    /// Moves pause `id` to `interval`, keeping its id and kind.
    public static func updating(
        _ id: Pause.ID, to interval: DateInterval, in entry: TimeEntry
    ) throws(TimerError) -> TimeEntry {
        try replacingPauses(of: entry, with: try moving(id, to: interval.start, interval.end, in: entry.pauses))
    }

    /// Deletes pause `id`; its time counts as active again.
    public static func removing(_ id: Pause.ID, from entry: TimeEntry) throws(TimerError) -> TimeEntry {
        try replacingPauses(of: entry, with: try without(id, in: entry.pauses))
    }

    /// Moves the entry's start and end. Pauses wholly outside the new span are dropped and pauses crossing it are
    /// clipped, so an editor never has to repair them.
    public static func retiming(
        _ entry: TimeEntry, startedAt: Date, endedAt: Date
    ) throws(TimerError) -> TimeEntry {
        guard endedAt >= startedAt else { throw .invalidEntry(.endBeforeStart) }
        var retimed = entry
        retimed.startedAt = startedAt
        retimed.endedAt = endedAt
        retimed.pauses = entry.pauses.compactMap { pause in
            let start = max(pause.startedAt, startedAt)
            let end = min(pause.endedAt, endedAt)
            guard end > start else { return nil }
            return Pause(id: pause.id, startedAt: start, endedAt: end, kind: pause.kind)
        }
        return try withAdjustedActiveTime(retimed, from: entry)
    }

    // MARK: - The current session

    /// Adds a finished `manual` pause to the session. It must end by `now` (or by the open pause, if paused).
    public static func adding(
        _ interval: DateInterval, to session: ActiveSession, at now: Date
    ) throws(TimerError) -> ActiveSession {
        try replacingPauses(of: session, with: session.pauses + [Pause(interval)], at: now)
    }

    /// Moves one of the session's finished pauses. The open pause can't be edited: Resume ends it.
    public static func updating(
        _ id: Pause.ID, to interval: DateInterval, in session: ActiveSession, at now: Date
    ) throws(TimerError) -> ActiveSession {
        try replacingPauses(
            of: session, with: try moving(id, to: interval.start, interval.end, in: session.pauses), at: now)
    }

    /// Deletes one of the session's finished pauses.
    public static func removing(_ id: Pause.ID, from session: ActiveSession) throws(TimerError) -> ActiveSession {
        var edited = session
        edited.pauses = try without(id, in: session.pauses)
        return edited
    }

    // MARK: - Several changes at once

    /// Removes, moves and adds pauses on `entry` together, then checks the final list once: a set of changes that is
    /// valid in the end is never refused for a state in between (spec timer-core D11).
    public static func applying(
        removed: [Pause.ID], changed: [Pause], added: [DateInterval], to entry: TimeEntry
    ) throws(TimerError) -> TimeEntry {
        try replacingPauses(
            of: entry, with: try finalPauses(entry.pauses, removed: removed, changed: changed, added: added))
    }

    /// The same for the current session's finished pauses.
    public static func applying(
        removed: [Pause.ID], changed: [Pause], added: [DateInterval], to session: ActiveSession, at now: Date
    ) throws(TimerError) -> ActiveSession {
        try replacingPauses(
            of: session, with: try finalPauses(session.pauses, removed: removed, changed: changed, added: added),
            at: now)
    }

    // MARK: - Private

    /// `pauses` with `removed` gone, `changed` moved (keeping id and kind) and `added` appended as `manual`.
    private static func finalPauses(
        _ pauses: [Pause], removed: [Pause.ID], changed: [Pause], added: [DateInterval]
    ) throws(TimerError) -> [Pause] {
        var result = pauses
        for id in removed {
            result = try without(id, in: result)
        }
        for pause in changed {
            result = try moving(pause.id, to: pause.startedAt, pause.endedAt, in: result)
        }
        return result + added.map(Pause.init)
    }

    private static func replacingPauses(of entry: TimeEntry, with pauses: [Pause]) throws(TimerError) -> TimeEntry {
        var edited = entry
        edited.pauses = pauses
        return try withAdjustedActiveTime(edited, from: entry)
    }

    private static func replacingPauses(
        of session: ActiveSession, with pauses: [Pause], at now: Date
    ) throws(TimerError) -> ActiveSession {
        var edited = session
        do {
            edited.pauses = try ModelRules.validatedPauses(
                pauses, from: session.firstStartedAt, to: session.pausedSince ?? max(now, session.firstStartedAt))
        } catch {
            throw .invalidPause(error)
        }
        return edited
    }

    /// Sets `edited`'s active time to its span minus its pauses minus the time `original` held unplaced, truncated
    /// to whole seconds, then validates it.
    private static func withAdjustedActiveTime(
        _ edited: TimeEntry, from original: TimeEntry
    ) throws(TimerError) -> TimeEntry {
        let unplaced = original.span - original.pauses.totalDuration - original.activeDuration
        let active = edited.span - edited.pauses.totalDuration - unplaced
        guard active >= TimerRules.minimumCommittable else {
            throw .tooShort(minimum: TimerRules.minimumCommittable)
        }
        var adjusted = edited
        adjusted.activeDuration = .seconds(active.components.seconds)
        do {
            return try adjusted.validated()
        } catch {
            switch error {
            case .emptyPause, .pausesOverlap, .pauseOutsideSpan: throw .invalidPause(error)
            default: throw .invalidEntry(error)
            }
        }
    }

    private static func moving(
        _ id: Pause.ID, to start: Date, _ end: Date, in pauses: [Pause]
    ) throws(TimerError) -> [Pause] {
        guard let index = pauses.firstIndex(where: { $0.id == id }) else { throw .pauseNotFound }
        var moved = pauses
        moved[index].startedAt = start
        moved[index].endedAt = end
        return moved
    }

    private static func without(_ id: Pause.ID, in pauses: [Pause]) throws(TimerError) -> [Pause] {
        guard pauses.contains(where: { $0.id == id }) else { throw .pauseNotFound }
        return pauses.filter { $0.id != id }
    }
}

extension Pause {
    /// A `manual` pause covering `interval`: the kind every pause added by hand gets.
    init(_ interval: DateInterval) {
        self.init(startedAt: interval.start, endedAt: interval.end, kind: .manual)
    }
}
