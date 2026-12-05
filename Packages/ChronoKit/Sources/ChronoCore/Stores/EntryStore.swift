import Foundation

/// Finished time entries.
public protocol EntryStore: Sendable {
    /// Entries overlapping `interval` (`startedAt < interval.end && endedAt > interval.start`), so entries
    /// that only touch an edge are excluded. Sorted by `startedAt`, then id.
    func entries(overlapping interval: DateInterval) async throws -> [TimeEntry]
    func entry(id: TimeEntry.ID) async throws -> TimeEntry?
    /// Throws `.invalidEntry` or `.unknownTag`; nothing is written then.
    func insert(_ entry: TimeEntry) async throws
    /// Replaces every field, including tags. Throws `.notFound`, `.invalidEntry` or `.unknownTag`.
    func update(_ entry: TimeEntry) async throws
    /// Throws `.notFound`.
    func delete(id: TimeEntry.ID) async throws
    /// Total active time per tag over entries overlapping `interval` (all time when `nil`), counting each
    /// entry's full active time. Tags without entries are absent. Per-day splitting belongs to `analytics`.
    func totalActiveDuration(byTagIn interval: DateInterval?) async throws -> [Tag.ID: Duration]
    /// Emits the entries overlapping `interval` immediately, then after every change that affects them.
    func observeEntries(overlapping interval: DateInterval) -> AsyncThrowingStream<[TimeEntry], any Error>
}

/// Shared rules every `EntryStore` applies, so the GRDB store and the fake agree.
public enum EntryRules {
    public static func overlaps(_ entry: TimeEntry, _ interval: DateInterval) -> Bool {
        entry.startedAt < interval.end && entry.endedAt > interval.start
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
