import Foundation

/// The single running or paused timer, stored with wall-clock timestamps so it survives quit, crash and reboot.
///
/// Active time = `accumulated` + (now − `resumedAt`) while running. `resumedAt == nil` means paused.
/// The timing rules themselves belong to `timer-core`.
public struct ActiveSession: Sendable, Equatable, Codable {
    public var title: String
    public var firstStartedAt: Date
    public var accumulated: Duration
    public var resumedAt: Date?
    public var isBillable: Bool
    public var notes: String?
    public var tagIDs: [Tag.ID]

    public init(
        title: String,
        firstStartedAt: Date,
        accumulated: Duration,
        resumedAt: Date?,
        isBillable: Bool,
        notes: String? = nil,
        tagIDs: [Tag.ID] = []
    ) {
        self.title = title
        self.firstStartedAt = firstStartedAt
        self.accumulated = accumulated
        self.resumedAt = resumedAt
        self.isBillable = isBillable
        self.notes = notes
        self.tagIDs = tagIDs
    }

    public var isRunning: Bool { resumedAt != nil }

    /// Returns a normalized copy (trimmed title, whole-second accumulated time, no repeated tags)
    /// or throws the first rule broken.
    public func validated() throws(EntryValidationError) -> ActiveSession {
        var copy = self
        copy.title = try ModelRules.normalizedTitle(title)
        copy.accumulated = try ModelRules.wholeSeconds(accumulated)
        copy.tagIDs = ModelRules.uniqued(tagIDs)
        return copy
    }
}
