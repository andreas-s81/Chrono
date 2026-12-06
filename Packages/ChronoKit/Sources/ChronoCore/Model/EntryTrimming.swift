import Foundation

/// What saving an entry changes in the entries it overlaps (spec timeline D7, revision 2026-12-06).
public struct EntryTrimPlan: Sendable, Equatable {
    /// Entries shortened (same id), their pauses clipped.
    public var updates: [TimeEntry] = []
    /// The later half of an entry that was split in two.
    public var inserts: [TimeEntry] = []
    /// Entries the new one covers completely, or that nothing worth keeping was left of.
    public var deletes: [TimeEntry.ID] = []

    public init() {}

    public var isEmpty: Bool { updates.isEmpty && inserts.isEmpty && deletes.isEmpty }

    /// How many existing entries the save touched.
    public var affectedCount: Int { updates.count + deletes.count }
}

/// Entries never overlap: the one just saved wins and the others make room (decided 2026-12-06). Pure; the store
/// applies the plan in the same transaction as the save.
public enum EntryTrimming {
    /// What has to change in `others` so that `entry` overlaps none of them. Touching is not overlapping.
    ///
    /// - An entry `entry` covers completely is deleted.
    /// - One that sticks out at one end is cut back to the edge of `entry`.
    /// - One that surrounds `entry` is split in two: the earlier part keeps its id, the later one gets `makeID()`
    ///   (and new ids for its pauses), with the same title, notes and tags.
    ///
    /// A pause the cut runs through is clipped. A part with less active time than a timer may commit
    /// (`TimerRules.minimumCommittable`) is not kept.
    public static func plan(
        placing entry: TimeEntry, among others: [TimeEntry], makeID: () -> UUID = UUID.init
    ) -> EntryTrimPlan {
        var plan = EntryTrimPlan()
        for other in others where other.id != entry.id && overlaps(other, entry) {
            let startsBefore = other.startedAt < entry.startedAt
            let endsAfter = other.endedAt > entry.endedAt
            let kept: TimeEntry?
            switch (startsBefore, endsAfter) {
            case (false, false):
                kept = nil
            case (true, false):
                kept = part(of: other, from: other.startedAt, to: entry.startedAt)
            case (false, true):
                kept = part(of: other, from: entry.endedAt, to: other.endedAt)
            case (true, true):
                kept = part(of: other, from: other.startedAt, to: entry.startedAt)
                if let later = part(of: other, from: entry.endedAt, to: other.endedAt, id: makeID()) {
                    plan.inserts.append(later)
                }
            }
            if let kept { plan.updates.append(kept) } else { plan.deletes.append(other.id) }
        }
        return plan
    }

    private static func overlaps(_ lhs: TimeEntry, _ rhs: TimeEntry) -> Bool {
        lhs.startedAt < rhs.endedAt && lhs.endedAt > rhs.startedAt
    }

    /// `entry` cut to `start…end`: under its own id, or under `id` as a new entry with fresh pause ids. `nil` when too
    /// little is left.
    private static func part(of entry: TimeEntry, from start: Date, to end: Date, id: UUID? = nil) -> TimeEntry? {
        var base = entry
        if let id {
            base.id = id
            // Time the entry held without a placed pause (a lunch deduction) stays with the earlier part.
            base.activeDuration = entry.span - entry.pauses.totalDuration
            base.pauses = entry.pauses.map { Pause(startedAt: $0.startedAt, endedAt: $0.endedAt, kind: $0.kind) }
        }
        return try? PauseEditing.retiming(base, startedAt: start, endedAt: end)
    }
}
