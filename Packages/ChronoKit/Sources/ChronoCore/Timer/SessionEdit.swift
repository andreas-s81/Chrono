import Foundation

/// Hand edits to the current session, applied together by `TimerService.apply` (spec timer-core, added by
/// `tracker`). It names the session it was made for, so it can't land on a later one.
public struct SessionEdit: Sendable, Equatable {
    /// The edited session's `firstStartedAt`.
    public var session: Date
    public var draft: SessionDraft
    public var removedPauses: [Pause.ID]
    /// Finished pauses with a new start or end; their kind stays.
    public var changedPauses: [Pause]
    public var addedPauses: [DateInterval]
    /// A new `firstStartedAt`, or `nil` to keep it (spec session-start-edit D4). Applied together with the pause
    /// edits, and the end result is checked once.
    public var startedAt: Date?

    public init(
        session: Date, draft: SessionDraft, removedPauses: [Pause.ID] = [], changedPauses: [Pause] = [],
        addedPauses: [DateInterval] = [], startedAt: Date? = nil
    ) {
        self.session = session
        self.draft = draft
        self.removedPauses = removedPauses
        self.changedPauses = changedPauses
        self.addedPauses = addedPauses
        self.startedAt = startedAt
    }
}
