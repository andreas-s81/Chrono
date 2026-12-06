import Foundation

/// Identifies one stored setting. Modules declare their own keys, e.g. `SettingKey("schedule.workweek")`.
public struct SettingKey: RawRepresentable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }
}

/// Key/value settings with `Codable` values, stored as JSON.
public protocol SettingsStore: Sendable {
    /// The stored value, or `nil` if the key isn't set. Throws `.unreadableSetting` if the stored value
    /// can't be read as `T`, so a bad read never looks like "not set".
    func value<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey) async throws -> T?
    /// Stores `value`; `nil` deletes the key.
    func setValue<T: Codable & Sendable>(_ value: T?, for key: SettingKey) async throws
    /// Emits the value immediately, then after every change to it (`nil` when unset). An unreadable value ends the
    /// stream with `.unreadableSetting`; observe a type that tolerates bad data if the stream must outlive it.
    func observeValue<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey) -> AsyncThrowingStream<T?, any Error>
}

/// The JSON format every `SettingsStore` uses, so the GRDB store and the fake agree.
public enum SettingsCoding {
    public static func encode<T: Encodable>(_ value: T, for key: SettingKey) throws(PersistenceError) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        do {
            return String(decoding: try encoder.encode(value), as: UTF8.self)
        } catch {
            throw .unreadableSetting(key: key.rawValue)
        }
    }

    public static func decode<T: Decodable>(_ type: T.Type, from json: String, for key: SettingKey)
        throws(PersistenceError) -> T
    {
        do {
            return try JSONDecoder().decode(type, from: Data(json.utf8))
        } catch {
            throw .unreadableSetting(key: key.rawValue)
        }
    }
}

extension SettingsCoding {
    /// Turns a stream of stored JSON into a stream of values, ending it with the decoding error.
    public static func decoding<T: Codable & Sendable>(
        _ type: T.Type, from stored: AsyncThrowingStream<String?, any Error>, for key: SettingKey
    ) -> AsyncThrowingStream<T?, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await json in stored {
                        continuation.yield(try json.map { json in try decode(T.self, from: json, for: key) })
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
