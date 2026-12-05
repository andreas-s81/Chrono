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
            try EntryRules.ensureKnown(entry.tagIDs, known: Set(state.tags.keys))
            state.entries[entry.id] = entry
            state.session = nil
        }
    }

    public func observe() -> AsyncThrowingStream<ActiveSession?, any Error> {
        backend.observe { $0.session }
    }
}
