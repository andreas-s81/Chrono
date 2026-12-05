import ChronoCore
import Foundation
import GRDB
import Testing

@testable import ChronoData

/// Migration "v2" (spec/SPEC-timer-core.md "Schema v2"), run on v1 data built in the test.
@Suite("Migration v2")
struct MigrationV2Tests {
    /// A database at v1 holding one tag and one entry with billable values, migrated to v2 (not further) afterwards.
    private func migratedFromV1() throws -> DatabaseQueue {
        let queue = try DatabaseQueue()
        try Migrations.migrator.migrate(queue, upTo: "v1")
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO tag (id, name, colorHex, isDefaultBillable, sortOrder, isArchived, createdAt)
                    VALUES ('T1', 'deepwork', '#ff6b35', 0, 3, 1, '2026-12-01 09:00:00.000');
                    INSERT INTO timeEntry (id, title, startedAt, endedAt, activeSeconds, isBillable, notes,
                                           createdAt, updatedAt)
                    VALUES ('E1', 'Focus', '2026-12-01 10:00:00.000', '2026-12-01 12:00:00.000', 5100, 1, 'n',
                            '2026-12-01 12:00:00.000', '2026-12-01 12:00:01.000');
                    INSERT INTO timeEntryTag (entryId, tagId, position) VALUES ('E1', 'T1', 0);
                    """)
        }
        try Migrations.migrator.migrate(queue, upTo: "v2")  // these tests check v2 itself; v3 has its own
        return queue
    }

    private func columns(_ table: String, _ db: Database) throws -> [String] {
        try Row.fetchAll(db, sql: "PRAGMA table_info(\(table))").map { $0["name"] }
    }

    @Test("Tags and entries have no billable column after v2")
    func billableColumnsDropped() throws {
        let (tag, entry) = try migratedFromV1().read { db in
            (try columns("tag", db), try columns("timeEntry", db))
        }
        #expect(tag == ["id", "name", "colorHex", "sortOrder", "isArchived", "createdAt"])
        #expect(entry == ["id", "title", "startedAt", "endedAt", "activeSeconds", "notes", "createdAt", "updatedAt"])
    }

    @Test("Existing tags, entries and their tags keep every other value")
    func rowsKeepTheirValues() throws {
        let (tag, entry, link) = try migratedFromV1().read { db in
            (
                try Row.fetchOne(db, sql: "SELECT * FROM tag"),
                try Row.fetchOne(db, sql: "SELECT * FROM timeEntry"),
                try Row.fetchOne(db, sql: "SELECT * FROM timeEntryTag")
            )
        }
        #expect(
            tag
                == [
                    "id": "T1", "name": "deepwork", "colorHex": "#ff6b35", "sortOrder": 3, "isArchived": 1,
                    "createdAt": "2026-12-01 09:00:00.000",
                ])
        #expect(
            entry
                == [
                    "id": "E1", "title": "Focus", "startedAt": "2026-12-01 10:00:00.000",
                    "endedAt": "2026-12-01 12:00:00.000", "activeSeconds": 5100, "notes": "n",
                    "createdAt": "2026-12-01 12:00:00.000", "updatedAt": "2026-12-01 12:00:01.000",
                ])
        #expect(link == ["entryId": "E1", "tagId": "T1", "position": 0])
    }

    @Test("No foreign key is broken by v2")
    func foreignKeysHold() throws {
        let violations = try migratedFromV1().read { db in try Row.fetchAll(db, sql: "PRAGMA foreign_key_check") }
        #expect(violations.isEmpty)
    }

    @Test("timeEntryPause matches the spec: columns, unique start per entry, cascade from the entry")
    func entryPauseTable() throws {
        let (columns, indexes, keys) = try migratedFromV1().read { db in
            (
                try columns("timeEntryPause", db),
                try String.fetchSet(
                    db, sql: "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'timeEntryPause'"),
                try Row.fetchAll(db, sql: "PRAGMA foreign_key_list(timeEntryPause)").map {
                    "\($0["from"] as String) -> \($0["table"] as String) ON DELETE \($0["on_delete"] as String)"
                }
            )
        }
        #expect(columns == ["id", "entryId", "startedAt", "endedAt", "kind"])
        #expect(indexes.contains("timeEntryPause_start"))
        #expect(keys == ["entryId -> timeEntry ON DELETE CASCADE"])
    }

    @Test("The schema rejects a pause that doesn't end after it starts, or has an unknown kind")
    func entryPauseChecks() throws {
        let queue = try migratedFromV1()
        let insert = "INSERT INTO timeEntryPause (id, entryId, startedAt, endedAt, kind) VALUES (?, 'E1', ?, ?, ?)"
        let bad: [[String]] = [
            ["P1", "2026-12-01 10:30:00.000", "2026-12-01 10:30:00.000", "manual"],
            ["P2", "2026-12-01 10:30:00.000", "2026-12-01 10:20:00.000", "manual"],
            ["P3", "2026-12-01 10:30:00.000", "2026-12-01 10:45:00.000", "break"],
        ]
        for values in bad {
            #expect(throws: DatabaseError.self) {
                try queue.write { db in try db.execute(sql: insert, arguments: StatementArguments(values)) }
            }
        }
        try queue.write { db in
            try db.execute(
                sql: insert, arguments: ["P4", "2026-12-01 10:30:00.000", "2026-12-01 10:45:00.000", "idle"])
        }
    }

    @Test("PauseKind's cases are exactly the kinds the schema allows (NFR MN2)")
    func pauseKindsMatchTheSchema() throws {
        let sql = try migratedFromV1().read { db in
            try String.fetchOne(db, sql: "SELECT sql FROM sqlite_master WHERE name = 'timeEntryPause'")
        }
        let allowed = try #require(sql?.firstMatch(of: /kind IN \(([^)]*)\)/)?.1)
        let kinds = allowed.split(separator: ",").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " '")) }
        #expect(kinds == PauseKind.allCases.map(\.rawValue))
    }
}
