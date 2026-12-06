import Foundation

/// In-memory `TagStore`. See `InMemoryStores`.
public struct InMemoryTagStore: TagStore {
    let backend: InMemoryBackend

    public func tags(includeArchived: Bool) async throws -> [Tag] {
        Self.visible(await backend.snapshot, includeArchived: includeArchived)
    }

    public func insert(_ tag: Tag) async throws {
        let tag = try Self.validate(tag)
        try await backend.mutate { (state) throws(PersistenceError) in
            guard state.tags[tag.id] == nil else { throw .duplicateID(tag.id) }
            try Self.ensureUnique(tag, in: state)
            state.tags[tag.id] = tag
        }
    }

    public func update(_ tag: Tag) async throws {
        let tag = try Self.validate(tag)
        try await backend.mutate { (state) throws(PersistenceError) in
            guard state.tags[tag.id] != nil else { throw .notFound }
            try Self.ensureUnique(tag, in: state)
            state.tags[tag.id] = tag
        }
    }

    public func delete(id: Tag.ID) async throws {
        try await backend.mutate { (state) throws(PersistenceError) in
            guard state.tags.removeValue(forKey: id) != nil else { throw .notFound }
            for var entry in state.entries.values where entry.tagIDs.contains(id) {  // like ON DELETE CASCADE
                entry.tagIDs.removeAll { $0 == id }
                state.entries[entry.id] = entry
            }
            state.session?.tagIDs.removeAll { $0 == id }
        }
    }

    public func reorder(_ ids: [Tag.ID]) async throws {
        try await backend.mutate { (state) throws(PersistenceError) in
            for tag in try TagRules.reordered(Array(state.tags.values), listing: ids) {
                state.tags[tag.id] = tag
            }
        }
    }

    public func observeTags(includeArchived: Bool) -> AsyncThrowingStream<[Tag], any Error> {
        backend.observe { Self.visible($0, includeArchived: includeArchived) }
    }

    private static func visible(_ state: InMemorySnapshot, includeArchived: Bool) -> [Tag] {
        TagRules.sorted(state.tags.values.filter { includeArchived || !$0.isArchived })
    }

    private static func validate(_ tag: Tag) throws(PersistenceError) -> Tag {
        do { return try tag.validated() } catch { throw .invalidTag(error) }
    }

    private static func ensureUnique(_ tag: Tag, in state: InMemorySnapshot) throws(PersistenceError) {
        let others = state.tags.values.filter { $0.id != tag.id }
        if others.contains(where: { TagRules.namesCollide($0.name, tag.name) }) { throw .duplicateTagName(tag.name) }
        if let code = tag.shortCode, others.contains(where: { TagRules.shortCodesCollide($0.shortCode, code) }) {
            throw .duplicateShortCode(code)
        }
    }
}
