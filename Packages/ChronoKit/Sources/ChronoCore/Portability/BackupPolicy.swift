import Foundation

/// How often Chrono makes a snapshot by itself (spec data-portability D3).
public enum BackupFrequency: String, Codable, CaseIterable, Sendable {
    case hourly, daily, weekly, onQuit

    /// The kind its snapshots carry.
    public var kind: SnapshotKind {
        switch self {
        case .hourly: .hourly
        case .daily: .daily
        case .weekly: .weekly
        case .onQuit: .quit
        }
    }
}

/// The user's backup settings: how often, and how much history to keep (spec data-portability D3, D4).
public struct BackupPolicy: Codable, Equatable, Sendable {
    public static let keepChoices = [14, 30, 60]
    public static let standard = BackupPolicy(frequency: .daily, keepLast: 30, pruneOlderThanDays: true)
    /// The age after which automatic snapshots are pruned when `pruneOlderThanDays` is on.
    public static let maximumAge: Duration = .hours(90 * 24)

    public var frequency: BackupFrequency
    /// How many automatic snapshots to keep; `nil` keeps all.
    public var keepLast: Int?
    public var pruneOlderThanDays: Bool

    public init(frequency: BackupFrequency, keepLast: Int?, pruneOlderThanDays: Bool) {
        self.frequency = frequency
        self.keepLast = keepLast
        self.pruneOlderThanDays = pruneOlderThanDays
    }

    /// A stored policy with a missing or unknown part falls back to the standard for that part.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let standard = Self.standard
        // best-effort: an unreadable stored part falls back to the standard
        frequency = (try? container.decode(BackupFrequency.self, forKey: .frequency)) ?? standard.frequency
        if try container.contains(.keepLast) && container.decodeNil(forKey: .keepLast) {
            keepLast = nil  // stored explicitly as "keep all"
        } else {
            // best-effort, as above
            keepLast = (try? container.decode(Int.self, forKey: .keepLast)) ?? standard.keepLast
        }
        // best-effort, as above
        pruneOlderThanDays =
            (try? container.decode(Bool.self, forKey: .pruneOlderThanDays)) ?? standard.pruneOlderThanDays
    }

    /// `keepLast` is written even when it is `nil`: `nil` means "keep all", a missing key means the standard.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(frequency, forKey: .frequency)
        try container.encode(keepLast, forKey: .keepLast)
        try container.encode(pruneOlderThanDays, forKey: .pruneOlderThanDays)
    }

    private enum CodingKeys: String, CodingKey {
        case frequency, keepLast, pruneOlderThanDays
    }
}

extension SettingKey {
    /// The stored `BackupPolicy` (spec data-portability D3, D4).
    public static let backupPolicy = SettingKey("backup.policy")
}
