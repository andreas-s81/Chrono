import Foundation

/// The single running or paused timer, stored with wall-clock timestamps so it survives quit, crash and reboot.
///
/// Nothing is accumulated: active time is the span so far minus the finished `pauses` (spec timer-core, D6 and
/// D10). `pausedSince == nil` means running; otherwise it is the start of the open pause, which is always
/// `manual` and becomes a finished pause on resume. The timing rules themselves live in `TimerRules`.
public struct ActiveSession: Sendable, Equatable, Codable {
    public var title: String
    public var firstStartedAt: Date
    public var pauses: [Pause]
    public var pausedSince: Date?
    public var notes: String?
    public var tagIDs: [Tag.ID]

    public init(
        title: String,
        firstStartedAt: Date,
        pauses: [Pause] = [],
        pausedSince: Date? = nil,
        notes: String? = nil,
        tagIDs: [Tag.ID] = []
    ) {
        self.title = title
        self.firstStartedAt = firstStartedAt
        self.pauses = pauses
        self.pausedSince = pausedSince
        self.notes = notes
        self.tagIDs = tagIDs
    }

    public var isRunning: Bool { pausedSince == nil }

    /// The end of the last finished pause, or the start if there is none: nothing may happen before it.
    public var lastBoundary: Date { pauses.last?.endedAt ?? firstStartedAt }

    /// Returns a normalized copy (trimmed title, no repeated tags, pauses sorted) or throws the first rule broken.
    /// Every pause lies between the start and `pausedSince` (open-ended while running).
    public func validated() throws(EntryValidationError) -> ActiveSession {
        var copy = self
        copy.title = try ModelRules.normalizedTitle(title)
        copy.tagIDs = ModelRules.uniqued(tagIDs)
        if let pausedSince, pausedSince < firstStartedAt { throw .endBeforeStart }
        copy.pauses = try ModelRules.validatedPauses(pauses, from: firstStartedAt, to: pausedSince)
        return copy
    }
}
