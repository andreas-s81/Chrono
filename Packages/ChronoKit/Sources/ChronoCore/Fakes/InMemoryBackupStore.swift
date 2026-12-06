import Foundation

/// A `BackupStore` that keeps its snapshots in memory, for previews and view-model tests. Tests set what fails.
public actor InMemoryBackupStore: BackupStore {
    /// What the next calls do wrong, for failure tests.
    public struct Failures: Sendable, Equatable {
        public var create = false
        public var delete = false
        public var commit = false
        public var prepare: BackupError?

        public init(create: Bool = false, delete: Bool = false, commit: Bool = false, prepare: BackupError? = nil) {
            self.create = create
            self.delete = delete
            self.commit = commit
            self.prepare = prepare
        }
    }

    public var failures: Failures
    /// The entry count every prepared restore reports.
    public var entryCount = 3
    /// Whether every prepared restore reports a timer in the backup.
    public var hasSession = false
    public private(set) var isPrepared = false
    public private(set) var isStaged = false
    public private(set) var madeKinds: [SnapshotKind] = []
    private var stored: [Snapshot]
    private static let size: Int64 = 4_096

    public init(snapshots: [Snapshot] = [], failures: Failures = Failures()) {
        stored = snapshots
        self.failures = failures
    }

    public func setHasSession(_ value: Bool) { hasSession = value }

    public func setFailures(_ failures: Failures) { self.failures = failures }

    public func snapshots() -> [Snapshot] {
        stored.sorted { ($0.date, $0.name) > ($1.date, $1.name) }
    }

    @discardableResult
    public func create(kind: SnapshotKind, at date: Date) throws -> Snapshot {
        if failures.create { throw BackupError.fileFailure("create failed") }
        var moment = date
        while stored.contains(where: { $0.name == SnapshotName.make(kind: kind, at: moment) }) {
            moment = moment.addingTimeInterval(1)
        }
        let name = SnapshotName.make(kind: kind, at: moment)
        // The date the name stands for, to the whole second, as `FileBackupStore` reports it.
        let snapshot = Snapshot(
            name: name, date: SnapshotName.parse(name)?.date ?? moment, kind: kind, byteCount: Self.size)
        stored.append(snapshot)
        madeKinds.append(kind)
        return snapshot
    }

    public func delete(_ snapshot: Snapshot) throws {
        if failures.delete { throw BackupError.fileFailure("delete failed") }
        guard stored.contains(where: { $0.id == snapshot.id }) else { throw BackupError.fileFailure("missing") }
        stored.removeAll { $0.id == snapshot.id }
    }

    public func prepareRestore(_ source: RestoreSource) throws -> SnapshotCheck {
        if let refusal = failures.prepare { throw refusal }
        isPrepared = true
        return SnapshotCheck(entryCount: entryCount, hasSession: hasSession)
    }

    public func commitRestore(at date: Date) throws {
        guard isPrepared else { throw BackupError.fileFailure("There is no prepared restore.") }
        if failures.commit { throw BackupError.fileFailure("commit failed") }
        try create(kind: .restore, at: date)
        isPrepared = false
        isStaged = true
    }

    public func cancelRestore() {
        isPrepared = false
        isStaged = false
    }

    public func contents(of snapshot: Snapshot) -> Data { Data(snapshot.name.utf8) }

    public func databaseCopy() -> Data { Data("database".utf8) }
}
