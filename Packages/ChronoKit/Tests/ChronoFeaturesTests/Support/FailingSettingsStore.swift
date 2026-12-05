import ChronoCore

/// A `SettingsStore` whose reads, writes or both fail, for the error paths of view models.
struct FailingSettingsStore: SettingsStore {
    struct Failure: Error, Equatable {}

    var failsReads = true
    var failsWrites = true

    func value<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey) async throws -> T? {
        if failsReads { throw Failure() }
        return nil
    }

    func setValue<T: Codable & Sendable>(_ value: T?, for key: SettingKey) async throws {
        if failsWrites { throw Failure() }
    }
}
