/// Why a timer command was refused (spec timer-core, `TimerService`). View models turn these into messages.
public enum TimerError: Error, Equatable, Sendable {
    /// The command needs a session and there is none.
    case noActiveSession
    /// An idle operation on a paused session: paused time never counts, so there is nothing to remove.
    case notRunning
    /// Less active time than `TimerRules.minimumCommittable` (D9): offer Discard instead.
    case tooShort(minimum: Duration)
    /// A deduction larger than the active time.
    case deductionExceedsActiveTime
    /// A negative deduction.
    case invalidDeduction
    /// No pause with the given id (D11).
    case pauseNotFound
    /// A hand-edited pause outside the span, overlapping another, or empty (D11).
    case invalidPause(EntryValidationError)
    /// An entry edit that breaks a non-pause rule, such as retiming to an end before the start (D11).
    case invalidEntry(EntryValidationError)
    /// A new start after now (spec session-start-edit D1).
    case startInFuture
    /// A new start at or after the end of the span: the open pause of a paused session (D1).
    case startAfterEnd
    /// The session the caller named has ended or been replaced; nothing was changed.
    case sessionChanged
    /// The store failed; nothing was changed.
    case persistence(PersistenceError)
}
