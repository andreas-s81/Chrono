import ChronoCore
import GRDB
import Testing

@testable import ChronoData

/// Migration "v5" (spec schedule D29), run on v4 data built in the test.
@Suite("Migration v5")
struct MigrationV5Tests {
    private func migratedFromV4() throws -> DatabaseQueue {
        let queue = try DatabaseQueue()
        try Migrations.migrator.migrate(queue, upTo: "v4")
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO setting (key, value) VALUES ('k', '1');
                    INSERT INTO targetOverride (day, targetSeconds) VALUES ('2026-12-09', 21600);
                    """)
        }
        try Migrations.migrator.migrate(queue)
        return queue
    }

    private func isRefused(_ sql: String, in queue: DatabaseQueue) -> Bool {
        do {
            try queue.write { db in try db.execute(sql: sql) }
            return false
        } catch {
            return true
        }
    }

    @Test("Existing rows are unchanged and the new table starts empty")
    func existingRowsSurvive() throws {
        let queue = try migratedFromV4()
        let (value, overrides, daysOff, check) = try queue.read { db in
            (
                try String.fetchOne(db, sql: "SELECT value FROM setting WHERE key = 'k'"),
                try Int.fetchOne(db, sql: "SELECT targetSeconds FROM targetOverride"),
                try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM dayOff"),
                try Row.fetchAll(db, sql: "PRAGMA foreign_key_check")
            )
        }
        #expect(value == "1")
        #expect(overrides == 21_600)
        #expect(daysOff == 0)
        #expect(check.isEmpty)
    }

    @Test("The CHECKs accept every DayOffKind and refuse other kinds and malformed days")
    func checks() throws {
        let queue = try migratedFromV4()
        func insert(_ day: String, _ kind: String) -> String {
            "INSERT OR REPLACE INTO dayOff (day, kind) VALUES ('\(day)', '\(kind)')"
        }
        for kind in DayOffKind.allCases { #expect(!isRefused(insert("2026-08-03", kind.rawValue), in: queue)) }
        #expect(isRefused(insert("2026-08-03", "holiday"), in: queue))
        #expect(isRefused(insert("3 August", "vacation"), in: queue))
    }
}
