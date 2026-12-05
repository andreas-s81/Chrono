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
