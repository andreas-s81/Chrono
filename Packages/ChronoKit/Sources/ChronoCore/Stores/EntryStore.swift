import Foundation

/// Finished time entries.
public protocol EntryStore: Sendable {
    /// Entries overlapping `interval` (`startedAt < interval.end && endedAt > interval.start`), so entries
    /// that only touch an edge are excluded. Sorted by `startedAt`, then id.
    func entries(overlapping interval: DateInterval) async throws -> [TimeEntry]
    func entry(id: TimeEntry.ID) async throws -> TimeEntry?
    /// Throws `.duplicateID`, `.invalidEntry` or `.unknownTag`; nothing is written then.
    func insert(_ entry: TimeEntry) async throws
    /// Replaces every field, including tags. Throws `.notFound`, `.invalidEntry` or `.unknownTag`.
    func update(_ entry: TimeEntry) async throws
    /// `insert`, and in the same transaction makes room: the entries `entry` overlaps are cut back, split or deleted
    /// (`EntryTrimming`), so nothing is half done when a write fails. Returns what changed besides `entry`.
    @discardableResult func insertMakingRoom(_ entry: TimeEntry) async throws -> EntryTrimPlan
    /// `update` that makes room in the same way.
    @discardableResult func updateMakingRoom(_ entry: TimeEntry) async throws -> EntryTrimPlan
    /// Throws `.notFound`.
    func delete(id: TimeEntry.ID) async throws
    /// Counts and active time of the entries that START in `interval` (all time when `nil`), overall and per tag
    /// (spec tags D4). Each entry counts in full; per-day splitting belongs to `analytics`.
    func totals(startingIn interval: DateInterval?) async throws -> EntryTotalsReport
    /// Emits `totals(startingIn:)` immediately, then after every change that affects it.
    func observeTotals(startingIn interval: DateInterval?) -> AsyncThrowingStream<EntryTotalsReport, any Error>
    /// Emits the entries overlapping `interval` immediately, then after every change that affects them.
    func observeEntries(overlapping interval: DateInterval) -> AsyncThrowingStream<[TimeEntry], any Error>
}

/// Shared rules every `EntryStore` applies, so the GRDB store and the fake agree.
public enum EntryRules {
    public static func overlaps(_ entry: TimeEntry, _ interval: DateInterval) -> Bool {
        entry.startedAt < interval.end && entry.endedAt > interval.start
    }

    /// Whether `entry` starts in `interval`: from its start (inclusive) to its end (exclusive), spec tags D4.
    public static func startsIn(_ entry: TimeEntry, _ interval: DateInterval) -> Bool {
        entry.startedAt >= interval.start && entry.startedAt < interval.end
    }

    /// Store order: `startedAt`, then id (as uppercase text, the way it is stored).
    public static func sorted(_ entries: some Sequence<TimeEntry>) -> [TimeEntry] {
        entries.sorted { ($0.startedAt, $0.id.uuidString) < ($1.startedAt, $1.id.uuidString) }
    }

    /// Validates `entry`, translating the reason into `PersistenceError.invalidEntry`.
    public static func validate(_ entry: TimeEntry) throws(PersistenceError) -> TimeEntry {
        do { return try entry.validated() } catch { throw .invalidEntry(error) }
    }

    /// Throws `.unknownTag` for the first id in `tagIDs` that `known` doesn't contain.
    public static func ensureKnown(_ tagIDs: [Tag.ID], known: Set<Tag.ID>) throws(PersistenceError) {
        if let unknown = tagIDs.first(where: { !known.contains($0) }) { throw .unknownTag(unknown) }
    }
}
