import ChronoCore
import Foundation
import GRDB
import Testing

@testable import ChronoData

/// Spec data-portability D5, D6 (revision 3): a file from outside is checked in full before it may replace the
/// database, and a restore whose database then fails to open is reverted at launch. Temporary folders only.
@Suite("Restore check and launch (spec data-portability D5, D6)", .timeLimit(.minutes(1)))
struct RestoreCheckTests {
    private static let later = Date.testReference.addingTimeInterval(86_400)

    /// A verified snapshot of a fixture with entries and a tag, copied to a file of its own, then changed by `tamper`
    /// on a connection without foreign keys or CHECK constraints, as an editor in another tool would.
    private func tamperedCopy(_ tamper: String) async throws -> (BackupFixture, URL) {
        let fixture = try await BackupFixture(entries: 2)
        let snapshot = try await fixture.store.create(kind: .manual, at: .testReference)
        let copy = fixture.folder.appendingPathComponent("chosen.sqlite")
        try FileManager.default.copyItem(at: fixture.backups.appendingPathComponent(snapshot.name), to: copy)
        var configuration = Configuration()
        configuration.foreignKeysEnabled = false
        let queue = try DatabaseQueue(path: copy.path(percentEncoded: false), configuration: configuration)
        try await queue.writeWithoutTransaction { db in
            try db.execute(sql: "PRAGMA ignore_check_constraints = ON")
            try db.execute(sql: tamper)
        }
        try queue.close()
        return (fixture, copy)
    }

    private func names(_ folder: URL) -> [String] {
        // best-effort: a missing folder is empty
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []).sorted()
    }

    @Test("An untouched snapshot passes")
    func genuinePasses() async throws {
        let (_, copy) = try await tamperedCopy("SELECT 1")
        try RestoreCheck.ensureUsable(copy)
    }

    @Test("A snapshot with days off passes")
    func daysOffPass() async throws {
        let (_, copy) = try await tamperedCopy(
            "INSERT INTO dayOff (day, kind) VALUES ('2026-08-03', 'vacation'), ('2026-08-04', 'timeOffInLieu')")
        try RestoreCheck.ensureUsable(copy)
    }

    @Test("An older schema with nothing extra passes: it migrates forward to exactly a fresh schema")
    func olderSchemaPasses() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("v1.sqlite")
        let queue = try DatabaseQueue(path: url.path(percentEncoded: false))
        try Migrations.migrator.migrate(queue, upTo: "v1")
        try queue.close()
        try RestoreCheck.ensureUsable(url)
    }

    @Test(
        "A file is refused when it couldn't be opened or used afterwards",
        arguments: [
            "DROP TABLE grdb_migrations",
            "DELETE FROM grdb_migrations WHERE identifier != 'v1'",
            "DELETE FROM grdb_migrations WHERE identifier = 'v1'",
            "CREATE TRIGGER vanish AFTER INSERT ON timeEntry BEGIN DELETE FROM timeEntry WHERE id = NEW.id; END",
            "CREATE VIEW extra AS SELECT * FROM tag",
            "CREATE TABLE extra (x)",
            "UPDATE timeEntryTag SET tagId = 'not a uuid'",
            "UPDATE timeEntry SET activeSeconds = -5",
            "UPDATE tag SET name = ''",
            "INSERT INTO dayOff (day, kind) VALUES ('2026-08-03', 'holiday')",
            "INSERT INTO dayOff (day, kind) VALUES ('not a day', 'vacation')",
        ])
    func tamperedRefused(_ tamper: String) async throws {
        let (fixture, copy) = try await tamperedCopy(tamper)
        #expect(throws: BackupError.notChrono) { try RestoreCheck.ensureUsable(copy) }
        await #expect(throws: BackupError.self) { try await fixture.store.prepareRestore(.file(copy)) }
        #expect(!names(fixture.folder).contains(PendingRestore.candidateFileName))
    }

    @Test("A staged file that fails the check at launch is renamed aside and the database stays")
    func stagedTamperedRefused() async throws {
        let (fixture, copy) = try await tamperedCopy("CREATE TABLE extra (x)")
        let pending = fixture.folder.appendingPathComponent(PendingRestore.pendingFileName)
        try FileManager.default.moveItem(at: copy, to: pending)
        guard case .failed(_, let keptAs) = PendingRestore.apply(beside: fixture.databaseURL, now: Self.later) else {
            Issue.record("expected .failed")
            return
        }
        #expect(keptAs != nil)
        #expect(try FileBackupStore.verify(fixture.databaseURL).entryCount == 2)
    }

    // MARK: Launch

    @Test("Launch removes unfinished snapshots and a stale candidate, and nothing else")
    func leftoversRemoved() async throws {
        let (folder, url, backups, kept) = try await {
            let fixture = try await BackupFixture()
            let snapshot = try await fixture.store.create(kind: .daily, at: .testReference)
            return (fixture.folder, fixture.databaseURL, fixture.backups, snapshot.name)
        }()
        let partial = SnapshotName.partial(SnapshotName.make(kind: .hourly, at: .testReference))
        try Data("half".utf8).write(to: backups.appendingPathComponent(partial))
        try Data("note".utf8).write(to: backups.appendingPathComponent(".notes.partial"))
        try Data("stale".utf8).write(to: folder.appendingPathComponent(PendingRestore.candidateFileName))

        let launch = try AppDatabase.launch(at: url, backups: backups, now: Self.later)

        #expect(launch.restore == .none)
        #expect(names(backups) == [".notes.partial", kept].sorted())
        #expect(!names(folder).contains(PendingRestore.candidateFileName))
    }

    @Test("A restored database that fails to open is reverted: the previous one comes back and opens")
    func failedOpenReverts() async throws {
        let (folder, url, backups) = try await {
            let fixture = try await BackupFixture(entries: 2)
            let snapshot = try await fixture.store.create(kind: .daily, at: .testReference)
            try await fixture.stores.entries.insert(makeEntry("After the snapshot", at: 900_000))
            _ = try await fixture.store.prepareRestore(.snapshot(snapshot))
            try await fixture.store.commitRestore(at: .testReference.addingTimeInterval(60))
            return (fixture.folder, fixture.databaseURL, fixture.backups)
        }()
        // Readable, so it passes every check, but a pool can't put a read-only file into WAL mode.
        let pending = folder.appendingPathComponent(PendingRestore.pendingFileName)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o400], ofItemAtPath: pending.path(percentEncoded: false))

        let launch = try AppDatabase.launch(at: url, backups: backups, now: Self.later)

        guard case .failed(_, let keptAs) = launch.restore else {
            Issue.record("expected .failed, got \(launch.restore)")
            return
        }
        #expect(keptAs?.lastPathComponent == "failed-restore-20261206-090000.sqlite")
        let entries = try await launch.database.stores(time: FixedTimeSource(.testReference)).entries
            .entries(overlapping: DateInterval(start: .distantPast, end: .distantFuture))
        #expect(entries.count == 3, "the previous database, with the entry added after the snapshot")
        #expect(names(folder.appendingPathComponent(PendingRestore.replacedFolderName)).isEmpty)
    }
}
