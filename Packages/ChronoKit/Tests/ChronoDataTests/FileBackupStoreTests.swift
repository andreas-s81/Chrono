import ChronoCore
import Foundation
import GRDB
import Testing

@testable import ChronoData

/// Spec data-portability D2, D5: a snapshot is one verified, self-contained file. Every test uses its own
/// temporary folder, never the real Application Support.
@Suite("File backup store (spec data-portability D2, D5)", .timeLimit(.minutes(1)))
struct FileBackupStoreTests {
    @Test("A snapshot of a WAL database is one file, and verifying it leaves no sidecar")
    func singleFile() async throws {
        let fixture = try await BackupFixture()
        let snapshot = try await fixture.store.create(kind: .manual, at: .testReference)
        #expect(fixture.files == [snapshot.name])
        #expect(snapshot.name == "chrono-20261205-090000-manual.sqlite")
        #expect(snapshot.byteCount > 0)
        #expect(snapshot.kind == .manual)
        let check = try FileBackupStore.verify(fixture.backups.appendingPathComponent(snapshot.name))
        #expect(check.entryCount == 3)
        #expect(fixture.files == [snapshot.name], "verifying added no -wal or -shm")
    }

    @Test("The snapshot holds what the source held, including tags and the WAL's content")
    func equalsSource() async throws {
        let fixture = try await BackupFixture()
        let snapshot = try await fixture.store.create(kind: .daily, at: .testReference)
        // Open a copy elsewhere, so reading it can't add files to the backup folder.
        let copy = fixture.folder.appendingPathComponent("copy.sqlite")
        try FileManager.default.copyItem(at: fixture.backups.appendingPathComponent(snapshot.name), to: copy)
        let reopened = try AppDatabase.onDisk(at: copy).stores(time: FixedTimeSource(.testReference))
        let everything = DateInterval(start: .distantPast, end: .distantFuture)
        let original = try await fixture.stores.entries.entries(overlapping: everything)
        #expect(try await reopened.entries.entries(overlapping: everything) == original)
        #expect(try await reopened.tags.tags(includeArchived: true) == fixture.stores.tags.tags(includeArchived: true))
    }

    @Test("Verification says whether the database holds a timer")
    func reportsSession() async throws {
        let fixture = try await BackupFixture(entries: 1)
        let without = try await fixture.store.create(kind: .manual, at: .testReference)
        #expect(try FileBackupStore.verify(fixture.backups.appendingPathComponent(without.name)).hasSession == false)
        try await fixture.stores.activeSession.save(makeSession())
        let with = try await fixture.store.create(kind: .manual, at: .testReference.addingTimeInterval(5))
        #expect(try FileBackupStore.verify(fixture.backups.appendingPathComponent(with.name)).hasSession)
    }

    @Test("The listing returns snapshots newest first and ignores every other file")
    func listing() async throws {
        let fixture = try await BackupFixture()
        try await fixture.store.create(kind: .daily, at: .testReference)
        try await fixture.store.create(kind: .hourly, at: .testReference.addingTimeInterval(3_600))
        for stray in [
            "notes.txt", "chrono.sqlite", ".chrono-20261205-090000-daily.sqlite.partial", "chrono-1-2-daily.sqlite",
        ] {
            try Data("x".utf8).write(to: fixture.backups.appendingPathComponent(stray))
        }
        let listed = try await fixture.store.snapshots()
        #expect(listed.map(\.kind) == [.hourly, .daily])
        #expect(listed.map(\.date) == [.testReference.addingTimeInterval(3_600), .testReference])
    }

    @Test("A folder that doesn't exist yet lists nothing")
    func missingFolder() async throws {
        let fixture = try await BackupFixture()
        #expect(try await fixture.store.snapshots().isEmpty)
    }

    @Test("A second snapshot in the same second gets the next free name and the first stays")
    func neverOverwrites() async throws {
        let fixture = try await BackupFixture()
        let first = try await fixture.store.create(kind: .manual, at: .testReference)
        let second = try await fixture.store.create(kind: .manual, at: .testReference)
        #expect(first.name != second.name)
        #expect(second.date == .testReference.addingTimeInterval(1))
        #expect(fixture.files.count == 2)
    }

    @Test("A snapshot made while another connection writes is consistent")
    func duringWrites() async throws {
        let fixture = try await BackupFixture(entries: 1)
        let writer = Task {
            for index in 0..<200 {
                try await fixture.stores.entries.insert(
                    makeEntry("W\(index)", at: TimeInterval(index + 10) * 60, length: 30))
            }
        }
        let snapshot = try await fixture.store.create(kind: .manual, at: .testReference)
        try await writer.value
        let check = try FileBackupStore.verify(fixture.backups.appendingPathComponent(snapshot.name))
        #expect((1...201).contains(check.entryCount))
    }

    @Test("An in-memory database can be snapshotted too")
    func inMemory() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = FileBackupStore(database: try AppDatabase.inMemory(), folder: folder, restoreFolder: folder)
        let snapshot = try await store.create(kind: .quit, at: .testReference)
        #expect(try FileBackupStore.verify(folder.appendingPathComponent(snapshot.name)).entryCount == 0)
    }

    @Test("The database copy for the SQLite export opens, verifies and holds the entries")
    func databaseCopy() async throws {
        let fixture = try await BackupFixture(entries: 4)
        let bytes = try await fixture.store.databaseCopy()
        let elsewhere = fixture.folder.appendingPathComponent("export.sqlite")
        try bytes.write(to: elsewhere)
        #expect(try FileBackupStore.verify(elsewhere).entryCount == 4)
        #expect(fixture.files.isEmpty, "nothing was left in the backup folder")
    }

    @Test("Pruning removes only what the policy says, keeps manual snapshots, and never touches other files")
    func prune() async throws {
        let fixture = try await BackupFixture(entries: 1)
        for day in 0..<5 {
            try await fixture.store.create(
                kind: .daily, at: .testReference.addingTimeInterval(TimeInterval(day) * 86_400))
        }
        let manual = try await fixture.store.create(kind: .manual, at: .testReference)
        try Data("keep me".utf8).write(to: fixture.backups.appendingPathComponent("notes.txt"))
        let policy = BackupPolicy(frequency: .daily, keepLast: 2, pruneOlderThanDays: false)
        let removed = try await fixture.store.prune(policy: policy, now: .testReference.addingTimeInterval(5 * 86_400))
        #expect(removed.count == 3)
        let left = try await fixture.store.snapshots()
        #expect(left.filter { $0.kind == .daily }.count == 2)
        #expect(left.contains(manual))
        #expect(fixture.files.contains("notes.txt"))
    }

    @Test("Only exact snapshot names can be deleted")
    func deleteRefusesOtherNames() async throws {
        let fixture = try await BackupFixture(entries: 1)
        try await fixture.store.create(kind: .manual, at: .testReference)
        let stray = Snapshot(name: "../chrono.sqlite", date: .testReference, kind: .manual, byteCount: 0)
        await #expect(throws: BackupError.self) { try await fixture.store.delete(stray) }
        let missing = Snapshot(
            name: SnapshotName.make(kind: .daily, at: .testReference), date: .testReference, kind: .daily, byteCount: 0)
        await #expect(throws: BackupError.self) { try await fixture.store.delete(missing) }
        #expect(FileManager.default.fileExists(atPath: fixture.databaseURL.path(percentEncoded: false)))
    }

    // MARK: Verification

    private func file(_ name: String, _ write: (URL) throws -> Void) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        try write(url)
        return url
    }

    @Test("A file that isn't a database is refused")
    func notADatabase() throws {
        let url = try file("a.sqlite") { try Data("hello, this is not sqlite".utf8).write(to: $0) }
        #expect(throws: BackupError.self) { try FileBackupStore.verify(url) }
    }

    @Test("A damaged database is refused")
    func corrupt() async throws {
        let fixture = try await BackupFixture(entries: 400)
        let snapshot = try await fixture.store.create(kind: .manual, at: .testReference)
        let url = fixture.backups.appendingPathComponent(snapshot.name)
        var bytes = try Data(contentsOf: url)
        let middle = bytes.count / 2
        for offset in middle..<min(bytes.count, middle + 4_096) { bytes[offset] = 0xAB }
        try bytes.write(to: url)
        #expect(throws: BackupError.self) { try FileBackupStore.verify(url) }
    }

    @Test("A SQLite file that isn't Chrono's is refused")
    func notChrono() throws {
        let url = try file("other.sqlite") { url in
            let queue = try DatabaseQueue(path: url.path(percentEncoded: false))
            try queue.write { try $0.execute(sql: "CREATE TABLE note (id INTEGER PRIMARY KEY)") }
        }
        #expect(throws: BackupError.notChrono) { try FileBackupStore.verify(url) }
    }

    @Test("A database with entries but no tag table isn't Chrono's")
    func noTagTable() throws {
        let url = try file("entries-only.sqlite") { url in
            let queue = try DatabaseQueue(path: url.path(percentEncoded: false))
            try queue.write { try $0.execute(sql: "CREATE TABLE timeEntry (id TEXT PRIMARY KEY)") }
        }
        #expect(throws: BackupError.notChrono) { try FileBackupStore.verify(url) }
    }

    @Test("A database from a newer Chrono is refused")
    func newerSchema() async throws {
        let fixture = try await BackupFixture()
        let snapshot = try await fixture.store.create(kind: .manual, at: .testReference)
        let url = fixture.backups.appendingPathComponent(snapshot.name)
        let queue = try DatabaseQueue(path: url.path(percentEncoded: false))
        try await queue.write { try $0.execute(sql: "INSERT INTO grdb_migrations (identifier) VALUES ('v99')") }
        try queue.close()
        #expect(throws: BackupError.newerSchema) { try FileBackupStore.verify(url) }
    }

    @Test("A database from an older Chrono is accepted")
    func olderSchema() throws {
        let url = try file("old.sqlite") { url in
            let queue = try DatabaseQueue(path: url.path(percentEncoded: false))
            try Migrations.migrator.migrate(queue, upTo: "v1")
            try queue.write { try $0.execute(sql: V1Fixtures.base) }
        }
        #expect(try FileBackupStore.verify(url).entryCount == 1)
    }

    @Test("A snapshot that fails verification is removed and reported")
    func failedSnapshotLeavesNothing() async throws {
        let fixture = try await BackupFixture()
        try FileManager.default.createDirectory(at: fixture.backups, withIntermediateDirectories: true)
        // A directory squatting on the partial name makes the copy fail.
        let name = SnapshotName.make(kind: .manual, at: .testReference)
        try FileManager.default.createDirectory(
            at: fixture.backups.appendingPathComponent(".\(name).partial"), withIntermediateDirectories: false)
        await #expect(throws: (any Error).self) { try await fixture.store.create(kind: .manual, at: .testReference) }
        #expect(try await fixture.store.snapshots().isEmpty)
    }
}
