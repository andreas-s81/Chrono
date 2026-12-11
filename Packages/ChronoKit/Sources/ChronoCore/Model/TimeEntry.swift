import Foundation

/// A finished block of tracked time.
///
/// `activeDuration` excludes paused time, so it can be shorter than `span` (the wall-clock length).
/// `tagIDs` is ordered: the first tag is the entry's primary tag. `pauses` are the stretches inside the span
/// that didn't count, sorted by start (spec timer-core, D10).
public struct TimeEntry: Identifiable, Sendable, Equatable, Codable {
    public static let maximumTitleLength = 500

    public var id: UUID
    public var title: String
    public var startedAt: Date
    public var endedAt: Date
    public var activeDuration: Duration
    public var notes: String?
    public var tagIDs: [Tag.ID]
    public var pauses: [Pause]

    public init(
        id: UUID = UUID(),
        title: String,
        startedAt: Date,
        endedAt: Date,
        activeDuration: Duration,
        notes: String? = nil,
        tagIDs: [Tag.ID] = [],
        pauses: [Pause] = []
    ) {
        self.id = id
        self.title = title
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.activeDuration = activeDuration
        self.notes = notes
        self.tagIDs = tagIDs
        self.pauses = pauses
    }

    /// Wall-clock length from start to end, including paused time.
    public var span: Duration { .between(startedAt, endedAt) }

    /// Returns a normalized copy (trimmed title, whole-second active time, no repeated tags, pauses sorted)
    /// or throws the first rule broken. Active time may be shorter than the span minus the pauses: a v1 entry's
    /// paused time and a lunch deduction stored without a pause have no placed interval.
    ///
    /// Stores call this before writing, so stored entries always round-trip unchanged.
    public func validated() throws(EntryValidationError) -> TimeEntry {
        var copy = self
        copy.title = try ModelRules.normalizedTitle(title)
        copy.tagIDs = ModelRules.uniqued(tagIDs)
        guard endedAt >= startedAt else { throw .endBeforeStart }
        copy.activeDuration = try ModelRules.wholeSeconds(activeDuration)
        copy.pauses = try ModelRules.validatedPauses(pauses, from: startedAt, to: endedAt)
        guard copy.activeDuration <= span - copy.pauses.totalDuration else { throw .activeDurationExceedsSpan }
        return copy
    }
}

public enum EntryValidationError: Error, Equatable, Sendable {
    case endBeforeStart
    case negativeActiveDuration
    case activeDurationExceedsSpan
    case titleTooLong(maximum: Int)
    /// A pause that ends at or before its start.
    case emptyPause
    /// Two pauses that overlap (touching is allowed).
    case pausesOverlap
    /// A pause that starts before the entry or session, or ends after it.
    case pauseOutsideSpan
}

/// Rules shared by `TimeEntry` and `ActiveSession`.
enum ModelRules {
    static func normalizedTitle(_ title: String) throws(EntryValidationError) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count <= TimeEntry.maximumTitleLength else {
            throw .titleTooLong(maximum: TimeEntry.maximumTitleLength)
        }
        return trimmed
    }

    /// Drops repeated ids, keeping each one's first position.
    static func uniqued(_ ids: [UUID]) -> [UUID] {
        var seen = Set<UUID>()
        return ids.filter { seen.insert($0).inserted }
    }

    static func wholeSeconds(_ duration: Duration) throws(EntryValidationError) -> Duration {
        guard duration >= .zero else { throw .negativeActiveDuration }
        return .seconds(duration.components.seconds)
    }
}
