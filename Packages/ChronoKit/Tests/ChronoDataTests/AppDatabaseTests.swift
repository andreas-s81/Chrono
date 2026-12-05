import ChronoCore
import CryptoKit
import Foundation
import GRDB
import Testing

@testable import ChronoData

/// A fresh, empty directory under the system temp dir, removed by the caller.
func makeTemporaryDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "ChronoDataTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func sha256(of url: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
}

@Suite("AppDatabase")
struct AppDatabaseTests {
    @Test("On disk: creates the folder and file and uses WAL")
    func onDiskUsesWAL() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }  // best-effort cleanup
        let file = directory.appending(path: "Chrono/chrono.sqlite")

        let database = try AppDatabase.onDisk(at: file)
        let mode = try database.writer.read { db in try String.fetchOne(db, sql: "PRAGMA journal_mode") }

        #expect(mode == "wal")
        #expect(FileManager.default.fileExists(atPath: file.path(percentEncoded: false)))
    }

    @Test("Checkpoint truncates the WAL file")
    func checkpointTruncatesWAL() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }  // best-effort cleanup
        let file = directory.appending(path: "chrono.sqlite")
        let wal = directory.appending(path: "chrono.sqlite-wal")
        let database = try AppDatabase.onDisk(at: file)
        try database.writer.write { db in
            try db.execute(sql: "INSERT INTO setting (key, value) VALUES ('k', '\"v\"')")
        }

        try database.checkpoint()

        let walSize =
            (try? FileManager.default.attributesOfItem(atPath: wal.path(percentEncoded: false))[.size]) as? Int
        #expect(walSize == nil || walSize == 0)
    }

    @Test("Reopening an existing file keeps its data and does not re-run migrations")
    func reopeningKeepsData() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }  // best-effort cleanup
        let file = directory.appending(path: "chrono.sqlite")
        do {
            let database = try AppDatabase.onDisk(at: file)
            try database.writer.write { db in
                try db.execute(sql: "INSERT INTO setting (key, value) VALUES ('k', '\"v\"')")
            }
        }

        let reopened = try AppDatabase.onDisk(at: file)
        let value = try reopened.writer.read { db in
            try String.fetchOne(db, sql: "SELECT value FROM setting WHERE key = 'k'")
        }
        #expect(value == "\"v\"")
    }

    @Test("A garbage file throws storageUnavailable and is left byte-for-byte unchanged")
    func garbageFileIsLeftUntouched() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }  // best-effort cleanup
        let file = directory.appending(path: "chrono.sqlite")
        try Data((0..<8_192).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) }).write(to: file)
        let before = try sha256(of: file)

        #expect {
            try AppDatabase.onDisk(at: file)
        } throws: { error in
            guard case .storageUnavailable(let path, _) = error as? ChronoCore.PersistenceError else { return false }
            return path == file.path(percentEncoded: false)
        }
        #expect(try sha256(of: file) == before)
    }

    @Test("A database from a newer Chrono (unknown migration) is refused, not modified")
    func newerSchemaIsRefused() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }  // best-effort cleanup
        let file = directory.appending(path: "chrono.sqlite")
        do {
            let database = try AppDatabase.onDisk(at: file)
            try database.writer.write { db in
                try db.execute(sql: "INSERT INTO grdb_migrations (identifier) VALUES ('v999')")
            }
            try database.checkpoint()
        }
        let before = try sha256(of: file)

        #expect {
            try AppDatabase.onDisk(at: file)
        } throws: { error in
            guard case .storageUnavailable = error as? ChronoCore.PersistenceError else { return false }
            return true
        }
        #expect(try sha256(of: file) == before)
    }
}
