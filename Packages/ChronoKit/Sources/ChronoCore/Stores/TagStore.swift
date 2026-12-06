/// Tags (lightweight projects). Names are unique ignoring case, including non-ASCII letters.
public protocol TagStore: Sendable {
    /// All tags sorted by `sortOrder`, archived ones only when `includeArchived` is true.
    func tags(includeArchived: Bool) async throws -> [Tag]
    /// Throws `.duplicateID`, `.duplicateTagName`, `.duplicateShortCode` or `.invalidTag`.
    func insert(_ tag: Tag) async throws
    /// Throws `.notFound`, `.duplicateTagName`, `.duplicateShortCode` or `.invalidTag`.
    func update(_ tag: Tag) async throws
    /// Removes the tag everywhere it is used; entries keep existing. Throws `.notFound`.
    func delete(id: Tag.ID) async throws
    /// Gives the listed tags `sortOrder` 0…k−1 in that order; unlisted tags follow in their current order.
    /// Throws `.notFound` (changing nothing) if any id is unknown.
    func reorder(_ ids: [Tag.ID]) async throws
    /// Emits the current tags immediately, then after every change that affects them.
    func observeTags(includeArchived: Bool) -> AsyncThrowingStream<[Tag], any Error>
}

/// Shared rules every `TagStore` applies, so the GRDB store and the fake agree.
public enum TagRules {
    /// Case-insensitive name comparison that also folds non-ASCII letters (`Büro` == `büro`).
    public static func namesCollide(_ lhs: String, _ rhs: String) -> Bool {
        lhs.lowercased() == rhs.lowercased()
    }

    /// Case-insensitive short-code comparison. Codes are ASCII uppercase once validated (spec tags D1).
    public static func shortCodesCollide(_ lhs: String?, _ rhs: String?) -> Bool {
        guard let lhs, let rhs else { return false }
        return lhs.uppercased() == rhs.uppercased()
    }

    /// The tags in display order: `sortOrder`, then name for ties.
    public static func sorted(_ tags: some Sequence<Tag>) -> [Tag] {
        tags.sorted { ($0.sortOrder, $0.name.lowercased()) < ($1.sortOrder, $1.name.lowercased()) }
    }

    /// New `sortOrder` values for `reorder(_:)`: listed ids first, the rest after in their current order.
    public static func reordered(_ current: [Tag], listing ids: [Tag.ID]) throws(PersistenceError) -> [Tag] {
        let byID = Dictionary(uniqueKeysWithValues: current.map { ($0.id, $0) })
        var listed: [Tag] = []
        for id in ids {
            guard let tag = byID[id] else { throw .notFound }
            listed.append(tag)
        }
        let listedIDs = Set(ids)
        let rest = sorted(current).filter { !listedIDs.contains($0.id) }
        return (listed + rest).enumerated().map { index, tag in
            var copy = tag
            copy.sortOrder = index
            return copy
        }
    }
}
