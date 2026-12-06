/// Why a snapshot was made (spec data-portability D2). The raw value is part of the file name.
public enum SnapshotKind: String, Sendable, Codable, CaseIterable {
    case hourly, daily, weekly, quit, manual
    /// The safety copy made just before a restore (D6).
    case restore

    /// Made by the schedule. Only these are pruned automatically (D4).
    public var isAutomatic: Bool {
        switch self {
        case .hourly, .daily, .weekly, .quit: true
        case .manual, .restore: false
        }
    }
}
