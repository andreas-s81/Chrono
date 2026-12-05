import Foundation

/// A finished block of tracked time.
///
/// `activeDuration` excludes paused time, so it can be shorter than `span` (the wall-clock length).
/// `tagIDs` is ordered: the first tag is the entry's primary tag.
public struct TimeEntry: Identifiable, Sendable, Equatable, Codable {
    public static let maximumTitleLength = 500

    public var id: UUID
    public var title: String
    public var startedAt: Date
    public var endedAt: Date
    public var activeDuration: Duration
    public var isBillable: Bool
    public var notes: String?
    public var tagIDs: [Tag.ID]

    public init(
        id: UUID = UUID(),
        title: String,
        startedAt: Date,
        endedAt: Date,
        activeDuration: Duration,
        isBillable: Bool,
        notes: String? = nil,
        tagIDs: [Tag.ID] = []
    ) {
        self.id = id
        self.title = title
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.activeDuration = activeDuration
        self.isBillable = isBillable
        self.notes = notes
        self.tagIDs = tagIDs
    }

    /// Wall-clock length from start to end, including paused time.
    public var span: Duration { .seconds(endedAt.timeIntervalSince(startedAt)) }

    /// Returns a normalized copy (trimmed title, whole-second active time, no repeated tags)
    /// or throws the first rule broken.
    ///
    /// Stores call this before writing, so stored entries always round-trip unchanged.
    public func validated() throws(EntryValidationError) -> TimeEntry {
        var copy = self
        copy.title = try ModelRules.normalizedTitle(title)
        copy.tagIDs = ModelRules.uniqued(tagIDs)
        guard endedAt >= startedAt else { throw .endBeforeStart }
        copy.activeDuration = try ModelRules.wholeSeconds(activeDuration)
        guard copy.activeDuration <= span else { throw .activeDurationExceedsSpan }
        return copy
    }
}

public enum EntryValidationError: Error, Equatable, Sendable {
    case endBeforeStart
    case negativeActiveDuration
    case activeDurationExceedsSpan
    case titleTooLong(maximum: Int)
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
