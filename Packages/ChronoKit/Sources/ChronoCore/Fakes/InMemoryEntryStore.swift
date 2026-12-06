import Foundation

/// In-memory `EntryStore`. See `InMemoryStores`.
public struct InMemoryEntryStore: EntryStore {
    let backend: InMemoryBackend

    public func entries(overlapping interval: DateInterval) async throws -> [TimeEntry] {
        Self.entries(in: await backend.snapshot, overlapping: interval)
    }

    public func entry(id: TimeEntry.ID) async throws -> TimeEntry? {
        await backend.snapshot.entries[id]
    }

    public func insert(_ entry: TimeEntry) async throws {
        let entry = try EntryRules.validate(entry)
        try await backend.mutate { (state) throws(PersistenceError) in
            guard state.entries[entry.id] == nil else { throw .duplicateID(entry.id) }
            try EntryRules.ensureKnown(entry.tagIDs, known: Set(state.tags.keys))
            state.entries[entry.id] = entry
        }
    }

    public func update(_ entry: TimeEntry) async throws {
        let entry = try EntryRules.validate(entry)
        try await backend.mutate { (state) throws(PersistenceError) in
            guard state.entries[entry.id] != nil else { throw .notFound }
            try EntryRules.ensureKnown(entry.tagIDs, known: Set(state.tags.keys))
            state.entries[entry.id] = entry
        }
    }

    public func insertMakingRoom(_ entry: TimeEntry) async throws -> EntryTrimPlan {
        let entry = try EntryRules.validate(entry)
        return try await backend.mutate { (state) throws(PersistenceError) in
            guard state.entries[entry.id] == nil else { throw .duplicateID(entry.id) }
            try EntryRules.ensureKnown(entry.tagIDs, known: Set(state.tags.keys))
            let plan = state.makeRoom(for: entry)
            state.entries[entry.id] = entry
            return plan
        }
    }

    public func updateMakingRoom(_ entry: TimeEntry) async throws -> EntryTrimPlan {
        let entry = try EntryRules.validate(entry)
        return try await backend.mutate { (state) throws(PersistenceError) in
            guard state.entries[entry.id] != nil else { throw .notFound }
            try EntryRules.ensureKnown(entry.tagIDs, known: Set(state.tags.keys))
            let plan = state.makeRoom(for: entry)
            state.entries[entry.id] = entry
            return plan
        }
    }

    public func delete(id: TimeEntry.ID) async throws {
        try await backend.mutate { (state) throws(PersistenceError) in
            guard state.entries.removeValue(forKey: id) != nil else { throw .notFound }
        }
    }

    public func totals(startingIn interval: DateInterval?) async throws -> EntryTotalsReport {
        EntryTotalsReport(entries: await backend.snapshot.entries.values, startingIn: interval)
    }

    public func observeTotals(startingIn interval: DateInterval?) -> AsyncThrowingStream<EntryTotalsReport, any Error> {
        backend.observe { EntryTotalsReport(entries: $0.entries.values, startingIn: interval) }
    }

    public func observeEntries(overlapping interval: DateInterval) -> AsyncThrowingStream<[TimeEntry], any Error> {
        backend.observe { Self.entries(in: $0, overlapping: interval) }
    }

    static func entries(in state: InMemorySnapshot, overlapping interval: DateInterval) -> [TimeEntry] {
        EntryRules.sorted(state.entries.values.filter { EntryRules.overlaps($0, interval) })
    }
}

extension InMemorySnapshot {
    /// Applies `EntryTrimming` for `entry` to the stored entries.
    @discardableResult
    mutating func makeRoom(for entry: TimeEntry) -> EntryTrimPlan {
        let plan = EntryTrimming.plan(placing: entry, among: Array(entries.values))
        for id in plan.deletes { entries[id] = nil }
        for trimmed in plan.updates + plan.inserts { entries[trimmed.id] = trimmed }
        return plan
    }
}
