import ChronoCore
import GRDB

/// SQLite-backed `SettingsStore`: one `setting` row per key, value as JSON text.
public struct GRDBSettingsStore: SettingsStore {
    private let writer: any DatabaseWriter

    public init(database: AppDatabase) {
        self.writer = database.writer
    }

    public func value<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey) async throws -> T? {
        let json = try await translatingErrors(path: writer.path) {
            try await writer.read { db in
                try String.fetchOne(db, sql: "SELECT value FROM setting WHERE key = ?", arguments: [key.rawValue])
            }
        }
        guard let json else { return nil }
        return try SettingsCoding.decode(type, from: json, for: key)
    }

    public func observeValue<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey)
        -> AsyncThrowingStream<T?, any Error>
    {
        let stored = ValueObservation.tracking { db in
            try String.fetchOne(db, sql: "SELECT value FROM setting WHERE key = ?", arguments: [key.rawValue])
        }
        .removeDuplicates()
        .stream(in: writer)
        return SettingsCoding.decoding(type, from: stored, for: key)
    }

    public func setValue<T: Codable & Sendable>(_ value: T?, for key: SettingKey) async throws {
        guard let value else {
            try await translatingErrors(path: writer.path) {
                try await writer.write { db in
                    try db.execute(sql: "DELETE FROM setting WHERE key = ?", arguments: [key.rawValue])
                }
            }
            return
        }
        let json = try SettingsCoding.encode(value, for: key)
        try await translatingErrors(path: writer.path) {
            try await writer.write { db in
                try db.execute(
                    sql:
                        "INSERT INTO setting (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                    arguments: [key.rawValue, json])
            }
        }
    }
}
