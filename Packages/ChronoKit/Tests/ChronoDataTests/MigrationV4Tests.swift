import ChronoCore
import GRDB
import Testing

@testable import ChronoData

/// Migration "v4" (spec/SPEC-schedule.md "Schema v4"), run on v3 data built in the test.
@Suite("Migration v4")
struct MigrationV4Tests {
    private func migratedFromV3() throws -> DatabaseQueue {
        let queue = try DatabaseQueue()
        try Migrations.migrator.migrate(queue, upTo: "v3")
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO tag (id, name, colorHex, sortOrder, isArchived, createdAt, shortCode)
                    VALUES ('T1', 'deepwork', '#ff6b35', 0, 0, '2026-12-01 09:00:00.000', 'DW');
                    INSERT INTO setting (key, value) VALUES ('k', '1');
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

    @Test("Existing rows are unchanged")
    func existingRowsSurvive() throws {
        let queue = try migratedFromV3()
        let (code, value, overrides) = try queue.read { db in
            (
                try String.fetchOne(db, sql: "SELECT shortCode FROM tag WHERE id = 'T1'"),
                try String.fetchOne(db, sql: "SELECT value FROM setting WHERE key = 'k'"),
                try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM targetOverride")
            )
        }
        #expect(code == "DW")
        #expect(value == "1")
        #expect(overrides == 0)
    }

    @Test("The CHECK limits agree with ScheduleLimits and PublicHoliday")
    func limits() throws {
        let queue = try migratedFromV3()
        let maximum = ScheduleLimits.targetOverride.upperBound.wholeSeconds
        func override(_ seconds: Int64, day: String = "2026-12-09") -> String {
            "INSERT OR REPLACE INTO targetOverride (day, targetSeconds) VALUES ('\(day)', \(seconds))"
        }
        #expect(!isRefused(override(0), in: queue))
        #expect(!isRefused(override(maximum), in: queue))
        #expect(isRefused(override(maximum + 1), in: queue))
        #expect(isRefused(override(-1), in: queue))
        #expect(isRefused(override(0, day: "9 December"), in: queue))

        let longest = PublicHoliday.maximumNameLength
        func country(_ code: String, _ length: Int) -> String {
            "INSERT OR REPLACE INTO holidayCountry (code, name) VALUES ('\(code)', '\(String(repeating: "x", count: length))')"
        }
        #expect(!isRefused(country("DE", longest), in: queue))
        #expect(isRefused(country("DE", longest + 1), in: queue))
        #expect(isRefused(country("DE", 0), in: queue))
        #expect(isRefused(country("de", 1), in: queue))
    }

    @Test("Deleting a fetched year removes its holidays")
    func cascade() throws {
        let queue = try migratedFromV3()
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO holidayYear (countryCode, year, fetchedAt) VALUES ('DE', 2026, '2026-12-01 09:00:00.000');
                    INSERT INTO publicHoliday (countryCode, year, day, localName, name)
                    VALUES ('DE', 2026, '2026-12-25', 'Weihnachten', 'Christmas Day');
                    DELETE FROM holidayYear;
                    """)
        }
        let left = try queue.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM publicHoliday") }
        #expect(left == 0)
    }
}
