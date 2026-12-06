/// In-memory `SettingsStore`. Keeps JSON like the real store, so type mismatches behave the same.
public struct InMemorySettingsStore: SettingsStore {
    let backend: InMemoryBackend

    public func value<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey) async throws -> T? {
        guard let json = await backend.snapshot.settings[key] else { return nil }
        return try SettingsCoding.decode(type, from: json, for: key)
    }

    public func observeValue<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey)
        -> AsyncThrowingStream<T?, any Error>
    {
        SettingsCoding.decoding(type, from: backend.observe { $0.settings[key] }, for: key)
    }

    public func setValue<T: Codable & Sendable>(_ value: T?, for key: SettingKey) async throws {
        let json = try value.map { (value) throws(PersistenceError) in try SettingsCoding.encode(value, for: key) }
        try await backend.mutate { (state) throws(PersistenceError) in state.settings[key] = json }
    }
}
