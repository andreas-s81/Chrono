/// Reordering rules for tags (spec tags D9). Only active tags move; archived ones keep their place, so they return to
/// it when unarchived.
public enum TagOrder {
    /// The full id order after `id` takes `target`'s place, or `nil` when nothing would change (same tag, or either
    /// one is unknown or archived).
    public static func moving(_ id: Tag.ID, onto target: Tag.ID, in tags: [Tag]) -> [Tag.ID]? {
        let ordered = TagRules.sorted(tags)
        var active = ordered.filter { !$0.isArchived }.map(\.id)
        guard id != target, let from = active.firstIndex(of: id), let to = active.firstIndex(of: target) else {
            return nil
        }
        active.remove(at: from)
        active.insert(id, at: to)
        var next = active.makeIterator()
        return ordered.map { $0.isArchived ? $0.id : next.next() ?? $0.id }
    }

    /// The active tag `offset` places from `id` among the active ones (−1 = the one before), or `nil` at either end.
    public static func neighbor(of id: Tag.ID, by offset: Int, in tags: [Tag]) -> Tag.ID? {
        let active = TagRules.sorted(tags).filter { !$0.isArchived }.map(\.id)
        guard let index = active.firstIndex(of: id), active.indices.contains(index + offset) else { return nil }
        return active[index + offset]
    }
}
