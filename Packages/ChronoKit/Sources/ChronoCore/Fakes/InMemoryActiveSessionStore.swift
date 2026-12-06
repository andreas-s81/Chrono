/// In-memory `ActiveSessionStore`. See `InMemoryStores`.
public struct InMemoryActiveSessionStore: ActiveSessionStore {
    let backend: InMemoryBackend

    public func load() async throws -> ActiveSession? {
        await backend.snapshot.session
    }

    public func save(_ session: ActiveSession) async throws {
        let session = try ActiveSessionRules.validate(session)
        try await backend.mutate { (state) throws(PersistenceError) in
            try EntryRules.ensureKnown(session.tagIDs, known: Set(state.tags.keys))
            state.session = session
        }
    }

    public func discard() async throws {
        try await backend.mutate { (state) throws(PersistenceError) in state.session = nil }
    }

    public func commit(_ entry: TimeEntry) async throws {
        let entry = try EntryRules.validate(entry)
        try await backend.mutate { (state) throws(PersistenceError) in
            guard state.session != nil else { throw .notFound }
            guard state.entries[entry.id] == nil else { throw .duplicateID(entry.id) }
            try EntryRules.ensureKnown(entry.tagIDs, known: Set(state.tags.keys))
            state.makeRoom(for: entry)
            state.entries[entry.id] = entry
            state.session = nil
        }
    }

    public func commit(_ entry: TimeEntry, thenStart next: ActiveSession) async throws {
        let entry = try EntryRules.validate(entry)
        let next = try ActiveSessionRules.validate(next)
        try await backend.mutate { (state) throws(PersistenceError) in
            guard state.session != nil else { throw .notFound }
            guard state.entries[entry.id] == nil else { throw .duplicateID(entry.id) }
            let known = Set(state.tags.keys)
            try EntryRules.ensureKnown(entry.tagIDs, known: known)
            try EntryRules.ensureKnown(next.tagIDs, known: known)
            state.makeRoom(for: entry)
            state.entries[entry.id] = entry
            state.session = next
        }
    }

    public func observe() -> AsyncThrowingStream<ActiveSession?, any Error> {
        backend.observe { $0.session }
    }
}
