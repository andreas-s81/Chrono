import Foundation

/// One snapshot file in the backup folder (spec data-portability D2). Read from the file's name and size,
/// never from the database, so the history survives a restore.
public struct Snapshot: Identifiable, Sendable, Equatable {
    /// The file name, which is unique in the folder.
    public var id: String { name }
    public let name: String
    public let date: Date
    public let kind: SnapshotKind
    public let byteCount: Int64

    public init(name: String, date: Date, kind: SnapshotKind, byteCount: Int64) {
        self.name = name
        self.date = date
        self.kind = kind
        self.byteCount = byteCount
    }
}

/// What verification learned about a database file (spec D5).
public struct SnapshotCheck: Sendable, Equatable {
    public let entryCount: Int
    /// The database holds a running or paused timer, which a restore brings back.
    public let hasSession: Bool

    public init(entryCount: Int, hasSession: Bool = false) {
        self.entryCount = entryCount
        self.hasSession = hasSession
    }
}
