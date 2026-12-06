import GRDB
import Testing

@testable import ChronoData

/// Every column of the latest schema as `name TYPE[ NOT NULL][ DEFAULT x][ PK]`, from spec/SPEC-persistence.md (v1)
/// changed by spec/SPEC-timer-core.md "Schema v2", spec/SPEC-tags.md "Schema v3" and spec/SPEC-schedule.md "Schema v4"
/// and "Schema v5".
private let expectedColumns: [String: [String]] = [
    "tag": [
        "id TEXT NOT NULL PK", "name TEXT NOT NULL", "colorHex TEXT NOT NULL", "sortOrder INTEGER NOT NULL",
        "isArchived BOOLEAN NOT NULL DEFAULT 0", "createdAt DATETIME NOT NULL", "shortCode TEXT", "summary TEXT",
        "kind TEXT", "weeklyTargetSeconds INTEGER",
    ],
    "timeEntry": [
        "id TEXT NOT NULL PK", "title TEXT NOT NULL", "startedAt DATETIME NOT NULL", "endedAt DATETIME NOT NULL",
        "activeSeconds INTEGER NOT NULL", "notes TEXT", "createdAt DATETIME NOT NULL", "updatedAt DATETIME NOT NULL",
    ],
    "timeEntryTag": ["entryId TEXT NOT NULL PK", "tagId TEXT NOT NULL PK", "position INTEGER NOT NULL"],
    "timeEntryPause": [
        "id TEXT NOT NULL PK", "entryId TEXT NOT NULL", "startedAt DATETIME NOT NULL", "endedAt DATETIME NOT NULL",
        "kind TEXT NOT NULL",
    ],
    "activeSession": [
        "id INTEGER PK", "title TEXT NOT NULL", "firstStartedAt DATETIME NOT NULL", "pausedSince DATETIME",
        "notes TEXT",
    ],
    "activeSessionTag": ["tagId TEXT NOT NULL PK", "position INTEGER NOT NULL"],
    "activeSessionPause": [
        "id TEXT NOT NULL PK", "sessionId INTEGER NOT NULL DEFAULT 1", "startedAt DATETIME NOT NULL",
        "endedAt DATETIME NOT NULL", "kind TEXT NOT NULL",
    ],
    "setting": ["key TEXT NOT NULL PK", "value TEXT NOT NULL"],
    "targetOverride": ["day TEXT NOT NULL PK", "targetSeconds INTEGER NOT NULL"],
    "dayOff": ["day TEXT NOT NULL PK", "kind TEXT NOT NULL"],
    "holidayCountry": ["code TEXT NOT NULL PK", "name TEXT NOT NULL"],
    "holidayYear": ["countryCode TEXT NOT NULL PK", "year INTEGER NOT NULL PK", "fetchedAt DATETIME NOT NULL"],
    "publicHoliday": [
        "countryCode TEXT NOT NULL", "year INTEGER NOT NULL", "day TEXT NOT NULL", "localName TEXT NOT NULL",
        "name TEXT NOT NULL", "subdivisionCodes TEXT",
    ],
]

private let expectedIndexes: Set<String> = [
    "timeEntry_startedAt", "timeEntry_endedAt", "timeEntryTag_tagId", "timeEntryPause_start",
    "activeSessionPause_start", "tag_shortCode", "publicHoliday_country_day",
]

private let expectedForeignKeys: Set<String> = [
    "timeEntryTag.entryId -> timeEntry.id ON DELETE CASCADE",
    "timeEntryTag.tagId -> tag.id ON DELETE CASCADE",
    "timeEntryPause.entryId -> timeEntry.id ON DELETE CASCADE",
    "activeSessionTag.tagId -> tag.id ON DELETE CASCADE",
    "activeSessionPause.sessionId -> activeSession.id ON DELETE CASCADE",
    "publicHoliday.countryCode -> holidayYear.countryCode ON DELETE CASCADE",
    "publicHoliday.year -> holidayYear.year ON DELETE CASCADE",
]

@Suite("Migration v2: schema")
struct MigrationV2SchemaTests {
    private func database() throws -> any DatabaseWriter {
        try AppDatabase.inMemory().writer
    }

    @Test("Tables and columns match the spec exactly")
    func tablesAndColumns() throws {
        let columns = try database().read { db in
            var result: [String: [String]] = [:]
            let tables = try String.fetchAll(
                db,
                sql: """
                    SELECT name FROM sqlite_master
                    WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'grdb_%'
                    """)
            for table in tables {
                result[table] = try Row.fetchAll(db, sql: "PRAGMA table_info(\(table))").map { row in
                    let notNull = row["notnull"] == 1 ? " NOT NULL" : ""
                    let defaultValue = (row["dflt_value"] as String?).map { " DEFAULT \($0)" } ?? ""
                    let primaryKey = (row["pk"] as Int) > 0 ? " PK" : ""
                    return "\(row["name"] as String) \(row["type"] as String)\(notNull)\(defaultValue)\(primaryKey)"
                }
            }
            return result
        }
        #expect(columns == expectedColumns)
    }

    @Test("Indexes and foreign keys match the spec exactly")
    func indexesAndForeignKeys() throws {
        let (indexes, keys) = try database().read { db in
            var keys: Set<String> = []
            for table in expectedColumns.keys {
                for row in try Row.fetchAll(db, sql: "PRAGMA foreign_key_list(\(table))") {
                    let (from, target, to): (String, String, String) = (row["from"], row["table"], row["to"])
                    keys.insert("\(table).\(from) -> \(target).\(to) ON DELETE \(row["on_delete"] as String)")
                }
            }
            let indexes = try String.fetchSet(
                db, sql: "SELECT name FROM sqlite_master WHERE type = 'index' AND sql IS NOT NULL")
            return (indexes, keys)
        }
        #expect(indexes == expectedIndexes)
        #expect(keys == expectedForeignKeys)
    }

    @Test("The session stays a single row; its pauses obey the same checks as an entry's")
    func sessionChecks() throws {
        let writer = try database()
        try writer.write { db in
            try db.execute(sql: "INSERT INTO activeSession (id, title, firstStartedAt) VALUES (1, 'x', '2026-12-05')")
        }
        let rejected = [
            "INSERT INTO activeSession (id, title, firstStartedAt) VALUES (2, 'x', '2026-12-05')",
            "INSERT INTO activeSessionPause (id, startedAt, endedAt, kind) VALUES ('a', '2026-12-05 10', '2026-12-05 10', 'manual')",
            "INSERT INTO activeSessionPause (id, startedAt, endedAt, kind) VALUES ('b', '2026-12-05 10', '2026-12-05 11', 'break')",
        ]
        for sql in rejected {
            #expect(throws: DatabaseError.self) { try writer.write { db in try db.execute(sql: sql) } }
        }
        try writer.write { db in
            try db.execute(
                sql:
                    "INSERT INTO activeSessionPause (id, startedAt, endedAt, kind) VALUES ('c', '2026-12-05 10', '2026-12-05 11', 'idle')"
            )
            try db.execute(sql: "DELETE FROM activeSession")
        }
        #expect(try writer.read { db in try Int.fetchOne(db, sql: "SELECT count(*) FROM activeSessionPause") } == 0)
    }
}
