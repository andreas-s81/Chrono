import ChronoCore
import Foundation
import GRDB
import Testing

@testable import ChronoData

/// Migration "v3" (spec/SPEC-tags.md "Schema v3"), run on v2 data built in the test.
@Suite("Migration v3")
struct MigrationV3Tests {
    /// A database at v2 holding one archived tag, one entry with a pause and its tag link, migrated afterwards.
    private func migratedFromV2() throws -> DatabaseQueue {
        let queue = try DatabaseQueue()
        try Migrations.migrator.migrate(queue, upTo: "v2")
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO tag (id, name, colorHex, sortOrder, isArchived, createdAt)
                    VALUES ('T1', 'deepwork', '#ff6b35', 3, 1, '2026-12-01 09:00:00.000');
                    INSERT INTO timeEntry (id, title, startedAt, endedAt, activeSeconds, notes, createdAt, updatedAt)
                    VALUES ('E1', 'Focus', '2026-12-01 10:00:00.000', '2026-12-01 12:00:00.000', 5100, 'n',
                            '2026-12-01 12:00:00.000', '2026-12-01 12:00:01.000');
                    INSERT INTO timeEntryTag (entryId, tagId, position) VALUES ('E1', 'T1', 0);
                    INSERT INTO timeEntryPause (id, entryId, startedAt, endedAt, kind)
                    VALUES ('P1', 'E1', '2026-12-01 10:30:00.000', '2026-12-01 10:45:00.000', 'manual');
                    """)
        }
        try Migrations.migrator.migrate(queue)
        return queue
    }

    @Test("Existing rows are unchanged and the new tag columns are NULL")
    func existingRowsSurvive() throws {
        let queue = try migratedFromV2()
        try queue.read { db in
            let tag = try #require(try Row.fetchOne(db, sql: "SELECT * FROM tag"))
            #expect(tag["id"] as String == "T1")
            #expect(tag["name"] as String == "deepwork")
            #expect(tag["sortOrder"] as Int == 3)
            #expect(tag["isArchived"] as Bool == true)
            for column in ["shortCode", "summary", "kind", "weeklyTargetSeconds"] {
                #expect((tag[column] as DatabaseValue).isNull, "\(column)")
            }
            #expect(try Int.fetchOne(db, sql: "SELECT activeSeconds FROM timeEntry WHERE id = 'E1'") == 5_100)
            #expect(try String.fetchOne(db, sql: "SELECT tagId FROM timeEntryTag") == "T1")
            #expect(try String.fetchOne(db, sql: "SELECT endedAt FROM timeEntryPause") == "2026-12-01 10:45:00.000")
            #expect(try Row.fetchAll(db, sql: "PRAGMA foreign_key_check").isEmpty)
        }
    }

    @Test("The SQL checks accept exactly what Tag.validated() accepts")
    func checksMatchTheModelLimits() throws {
        let queue = try migratedFromV2()
        let target = (
            min: Int(TagTarget.range.lowerBound.components.seconds),
            max: Int(TagTarget.range.upperBound.components.seconds),
            step: Int(TagTarget.step.components.seconds)
        )
        let longestCode = String(repeating: "A", count: ShortCode.lengthRange.upperBound)
        let accepted: [(String, any DatabaseValueConvertible)] = [
            ("shortCode", String(repeating: "A", count: ShortCode.lengthRange.lowerBound)),
            ("shortCode", longestCode), ("shortCode", "W2"),
            ("summary", String(repeating: "s", count: Tag.maximumSummaryLength)),
            ("kind", String(repeating: "k", count: Tag.maximumKindLength)),
            ("weeklyTargetSeconds", target.min), ("weeklyTargetSeconds", target.max),
        ]
        let rejected: [(String, any DatabaseValueConvertible)] = [
            ("shortCode", "A"), ("shortCode", longestCode + "A"), ("shortCode", "1AB"), ("shortCode", "ab"),
            ("shortCode", "A-B"), ("summary", String(repeating: "s", count: Tag.maximumSummaryLength + 1)),
            ("summary", ""), ("kind", String(repeating: "k", count: Tag.maximumKindLength + 1)), ("kind", ""),
            ("weeklyTargetSeconds", 0), ("weeklyTargetSeconds", target.max + target.step),
            ("weeklyTargetSeconds", target.min + target.step / 2),
        ]
        for (column, value) in accepted {
            try queue.write { db in
                try db.execute(sql: "UPDATE tag SET \(column) = ? WHERE id = 'T1'", arguments: [value])
                try db.execute(sql: "UPDATE tag SET \(column) = NULL WHERE id = 'T1'")
            }
        }
        for (column, value) in rejected {
            #expect(throws: DatabaseError.self, "\(column) = \(value)") {
                try queue.write { db in
                    try db.execute(sql: "UPDATE tag SET \(column) = ? WHERE id = 'T1'", arguments: [value])
                }
            }
        }
    }

    @Test("Short codes are unique ignoring case; NULL codes never collide")
    func shortCodeIndex() throws {
        let queue = try migratedFromV2()
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO tag (id, name, colorHex, sortOrder, isArchived, createdAt)
                    VALUES ('T2', 'writing', '#4ea8de', 4, 0, '2026-12-01 09:00:00.000'),
                           ('T3', 'reading', '#4ea8de', 5, 0, '2026-12-01 09:00:00.000');
                    UPDATE tag SET shortCode = 'WRT' WHERE id = 'T2';
                    """)
        }
        #expect(throws: DatabaseError.self) {
            try queue.write { db in try db.execute(sql: "UPDATE tag SET shortCode = 'WRT' WHERE id = 'T3'") }
        }
    }
}
