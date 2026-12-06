import ChronoCore
import Foundation
import GRDB
import Testing

@testable import ChronoData

/// Spec data-portability D6: a restore is staged, then applied at the next launch before the database opens.
/// Temporary folders only.
@Suite("Restore (spec data-portability D6)", .timeLimit(.minutes(1)))
struct RestoreTests {
    private static let later = Date.testReference.addingTimeInterval(86_400)

    private func names(_ folder: URL) -> [String] {
        // best-effort: a missing folder is empty
        let listed = try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
        return (listed ?? []).sorted()
    }

    /// The name the files moved to `Replaced/` get: the staged file's creation date.
    private func pendingStamp(in folder: URL) throws -> String {
        let pending = folder.appendingPathComponent(PendingRestore.pendingFileName)
        let created = try #require(try pending.resourceValues(forKeys: [.creationDateKey]).creationDate)
        return SnapshotName.stamp(created)
    }

    private func entryCount(at url: URL) throws -> Int {
        try FileBackupStore.verify(url).entryCount
    }

    /// Prepares and commits a restore of a snapshot taken with `entries` entries, then adds one more entry to
    /// the live database, so the live data differs from the snapshot.
    private func stagedRestore(snapshotEntries: Int = 2) async throws -> (BackupFixture, Snapshot) {
        let fixture = try await BackupFixture(entries: snapshotEntries)
        let snapshot = try await fixture.store.create(kind: .daily, at: .testReference)
        try await fixture.stores.entries.insert(makeEntry("After the snapshot", at: 900_000))
        _ = try await fixture.store.prepareRestore(.snapshot(snapshot))
        try await fixture.store.commitRestore(at: .testReference.addingTimeInterval(60))
        return (fixture, snapshot)
    }

    @Test("Preparing verifies and copies; nothing is staged yet")
    func prepare() async throws {
        let fixture = try await BackupFixture(entries: 4)
        let snapshot = try await fixture.store.create(kind: .manual, at: .testReference)
        let check = try await fixture.store.prepareRestore(.snapshot(snapshot))
        #expect(check.entryCount == 4)
        #expect(names(fixture.folder).contains(PendingRestore.candidateFileName))
        #expect(!names(fixture.folder).contains(PendingRestore.pendingFileName))
    }

    @Test("Committing makes a 'before restore' snapshot of the current data and stages the file")
    func commit() async throws {
        let (fixture, _) = try await stagedRestore()
        let listed = try await fixture.store.snapshots()
        #expect(listed.map(\.kind) == [.restore, .daily])
        let safety = fixture.backups.appendingPathComponent(listed[0].name)
        #expect(try entryCount(at: safety) == 3, "the safety copy holds the live data, not the restored data")
        let names = names(fixture.folder)
        #expect(names.contains(PendingRestore.pendingFileName))
        #expect(!names.contains(PendingRestore.candidateFileName))
    }

    @Test("Cancelling removes everything staged or prepared")
    func cancel() async throws {
        let (fixture, _) = try await stagedRestore()
        try await fixture.store.cancelRestore()
        let names = names(fixture.folder)
        #expect(!names.contains(PendingRestore.pendingFileName))
        #expect(!names.contains(PendingRestore.candidateFileName))
        try await fixture.store.cancelRestore()  // nothing left: still fine
    }

    @Test("Committing without a prepared restore throws and changes nothing")
    func commitWithoutPrepare() async throws {
        let fixture = try await BackupFixture()
        await #expect(throws: BackupError.self) { try await fixture.store.commitRestore(at: .testReference) }
        #expect(try await fixture.store.snapshots().isEmpty)
    }

    @Test("A failing safety snapshot stages nothing")
    func safetyFails() async throws {
        let fixture = try await BackupFixture()
        let snapshot = try await fixture.store.create(kind: .manual, at: .testReference)
        _ = try await fixture.store.prepareRestore(.snapshot(snapshot))
        // A directory squatting on the partial name of the safety snapshot's file makes its copy fail.
        let blocked = SnapshotName.make(kind: .restore, at: .testReference)
        try FileManager.default.createDirectory(
            at: fixture.backups.appendingPathComponent(".\(blocked).partial"), withIntermediateDirectories: false)
        await #expect(throws: (any Error).self) { try await fixture.store.commitRestore(at: .testReference) }
        #expect(!names(fixture.folder).contains(PendingRestore.pendingFileName))
    }

    @Test("A chosen file is copied in and verified; a bad one is refused and leaves nothing")
    func fromFile() async throws {
        let fixture = try await BackupFixture(entries: 5)
        let good = fixture.folder.appendingPathComponent("elsewhere.sqlite")
        try FileManager.default.copyItem(at: fixture.databaseURL, to: good)
        // The copy of a WAL database needs its WAL: take a snapshot instead, which is self-contained.
        let snapshot = try await fixture.store.create(kind: .manual, at: .testReference)
        try FileManager.default.removeItem(at: good)
        try FileManager.default.copyItem(at: fixture.backups.appendingPathComponent(snapshot.name), to: good)
        #expect(try await fixture.store.prepareRestore(.file(good)).entryCount == 5)

        let bad = fixture.folder.appendingPathComponent("bad.sqlite")
        try Data("nope".utf8).write(to: bad)
        await #expect(throws: BackupError.self) { try await fixture.store.prepareRestore(.file(bad)) }
        #expect(!names(fixture.folder).contains(PendingRestore.candidateFileName))
        await #expect(throws: BackupError.self) {
            try await fixture.store.prepareRestore(.file(fixture.folder.appendingPathComponent("missing.sqlite")))
        }
    }

    @Test("A chosen database in WAL mode brings its -wal along and restores as one file")
    func fromWALFile() async throws {
        let fixture = try await BackupFixture(entries: 6)
        let elsewhere = fixture.folder.appendingPathComponent("elsewhere", isDirectory: true)
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        let main = elsewhere.appendingPathComponent("chosen.sqlite")
        // The live pool is still open, so the recent commits are in the -wal, not in the main file.
        try FileManager.default.copyItem(at: fixture.databaseURL, to: main)
        try FileManager.default.copyItem(
            at: URL(fileURLWithPath: fixture.databaseURL.path(percentEncoded: false) + "-wal"),
            to: URL(fileURLWithPath: main.path(percentEncoded: false) + "-wal"))
        #expect(try await fixture.store.prepareRestore(.file(main)).entryCount == 6)
        let candidate = fixture.folder.appendingPathComponent(PendingRestore.candidateFileName)
        #expect(!names(fixture.folder).contains { $0.hasPrefix(PendingRestore.candidateFileName + "-") })
        #expect(try entryCount(at: candidate) == 6)
    }

    @Test("A WAL-mode file whose -wal can't be read and whose main file holds nothing is refused")
    func fromWALFileWithoutWAL() async throws {
        let fixture = try await BackupFixture(entries: 6)
        let main = fixture.folder.appendingPathComponent("lonely.sqlite")
        try FileManager.default.copyItem(at: fixture.databaseURL, to: main)
        await #expect(throws: BackupError.self) { try await fixture.store.prepareRestore(.file(main)) }
        #expect(!names(fixture.folder).contains { $0.hasPrefix(PendingRestore.candidateFileName) })
    }

    // MARK: Applying at launch

    @Test("Nothing staged: nothing happens")
    func nothingPending() async throws {
        let fixture = try await BackupFixture()
        let before = names(fixture.folder)
        #expect(PendingRestore.apply(beside: fixture.databaseURL, now: Self.later) == .none)
        #expect(names(fixture.folder) == before)
    }

    @Test("A staged restore replaces the database, and the old one moves to Replaced with its sidecars")
    func applies() async throws {
        // Everything is released before applying, as at launch: nothing has the database open.
        let (folder, url) = try await {
            let (fixture, _) = try await stagedRestore(snapshotEntries: 2)
            return (fixture.folder, fixture.databaseURL)
        }()
        for suffix in ["-wal", "-shm"] {
            try Data("left over".utf8).write(to: URL(fileURLWithPath: url.path(percentEncoded: false) + suffix))
        }
        let stamp = try pendingStamp(in: folder)
        let outcome = PendingRestore.apply(beside: url, now: Self.later)
        guard case .restored(let applied) = outcome else {
            Issue.record("expected .restored, got \(outcome)")
            return
        }
        #expect(try entryCount(at: url) == 2, "the restored data is now the database")
        #expect(!names(folder).contains(PendingRestore.pendingFileName))
        #expect(
            names(applied.replacedTo) == [
                "chrono-\(stamp).sqlite", "chrono-\(stamp).sqlite-shm", "chrono-\(stamp).sqlite-wal",
            ], "named after the staged file, so a retry after a crash keeps them together")
        #expect(!names(folder).contains(where: { $0.hasPrefix("chrono.sqlite-") }))
        _ = try AppDatabase.onDisk(at: url)  // the restored file opens and migrates like any other
    }

    @Test("A staged file that fails verification is renamed aside and the database stays")
    func badPending() async throws {
        let fixture = try await BackupFixture()
        let pending = fixture.folder.appendingPathComponent(PendingRestore.pendingFileName)
        try Data("garbage".utf8).write(to: pending)
        let before = try Data(contentsOf: fixture.databaseURL)
        let outcome = PendingRestore.apply(beside: fixture.databaseURL, now: Self.later)
        guard case .failed(_, let keptAs) = outcome else {
            Issue.record("expected .failed, got \(outcome)")
            return
        }
        #expect(keptAs?.lastPathComponent == "failed-restore-20261206-090000.sqlite")
        #expect(!names(fixture.folder).contains(PendingRestore.pendingFileName), "not retried at the next launch")
        #expect(try Data(contentsOf: fixture.databaseURL) == before)
        #expect(PendingRestore.apply(beside: fixture.databaseURL, now: Self.later) == .none)
    }

    @Test("When the old database can't be moved aside, nothing moves and the current database stays")
    func moveFails() async throws {
        let (fixture, _) = try await stagedRestore()
        let replaced = fixture.folder.appendingPathComponent(PendingRestore.replacedFolderName)
        try FileManager.default.createDirectory(at: replaced, withIntermediateDirectories: true)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o500], ofItemAtPath: replaced.path(percentEncoded: false))
        defer {
            // best-effort: lets the temporary folder be removed
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o700], ofItemAtPath: replaced.path(percentEncoded: false))
        }
        let outcome = PendingRestore.apply(beside: fixture.databaseURL, now: Self.later)
        guard case .failed(_, let keptAs) = outcome else {
            Issue.record("expected .failed, got \(outcome)")
            return
        }
        #expect(keptAs != nil)
        #expect(names(fixture.folder).contains("chrono.sqlite"))
        #expect(!names(fixture.folder).contains(PendingRestore.pendingFileName))
        #expect(names(replaced).isEmpty)
        #expect(
            try entryCount(at: fixture.databaseURL) == 3, "still the live data, with the entry added after the snapshot"
        )
    }

    @Test("When a later file can't be moved aside, the ones already moved come back")
    func laterMoveFailsRollsBack() async throws {
        let (folder, url) = try await {
            let (fixture, _) = try await stagedRestore()
            return (fixture.folder, fixture.databaseURL)
        }()
        let wal = URL(fileURLWithPath: url.path(percentEncoded: false) + "-wal")
        if !FileManager.default.fileExists(atPath: wal.path(percentEncoded: false)) {
            try Data().write(to: wal)
        }
        // The main file moves first; a folder squatting on the -wal's target makes the second move fail.
        let replaced = folder.appendingPathComponent(PendingRestore.replacedFolderName)
        let blocker = replaced.appendingPathComponent("chrono-\(try pendingStamp(in: folder)).sqlite-wal")
        try FileManager.default.createDirectory(at: blocker, withIntermediateDirectories: true)

        let outcome = PendingRestore.apply(beside: url, now: Self.later)
        guard case .failed = outcome else {
            Issue.record("expected .failed, got \(outcome)")
            return
        }
        #expect(try entryCount(at: url) == 3, "the live database is back where it was, with all its entries")
        #expect(FileManager.default.fileExists(atPath: wal.path(percentEncoded: false)))
        #expect(names(replaced) == [blocker.lastPathComponent], "nothing of the live database stays in Replaced")
        #expect(!names(folder).contains(PendingRestore.pendingFileName))
    }

    @Test("A snapshot whose name isn't exactly a snapshot name can't be restored")
    func foreignSnapshotName() async throws {
        let fixture = try await BackupFixture()
        let foreign = Snapshot(name: "../chrono.sqlite", date: .testReference, kind: .manual, byteCount: 0)
        await #expect(throws: BackupError.self) { try await fixture.store.prepareRestore(.snapshot(foreign)) }
        #expect(!names(fixture.folder).contains(PendingRestore.candidateFileName))
    }
}
