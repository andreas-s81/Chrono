import GRDB
import Testing

@testable import ChronoData

/// One column as reported by `PRAGMA table_info`.
private struct Column: Equatable, CustomStringConvertible {
    let name: String
    let type: String
    let notNull: Bool
    let defaultValue: String?
    let primaryKey: Bool

    init(_ name: String, _ type: String, notNull: Bool, default defaultValue: String? = nil, pk: Bool = false) {
        self.name = name
        self.type = type
        self.notNull = notNull
        self.defaultValue = defaultValue
        self.primaryKey = pk
    }

    var description: String { "\(name) \(type)\(notNull ? " NOT NULL" : "")\(primaryKey ? " PK" : "")" }
}

/// Schema v1 exactly as written in spec/SPEC-persistence.md.
private let expectedColumns: [String: [Column]] = [
    "tag": [
        Column("id", "TEXT", notNull: true, pk: true),
        Column("name", "TEXT", notNull: true),
        Column("colorHex", "TEXT", notNull: true),
        Column("isDefaultBillable", "BOOLEAN", notNull: true, default: "1"),
        Column("sortOrder", "INTEGER", notNull: true),
        Column("isArchived", "BOOLEAN", notNull: true, default: "0"),
        Column("createdAt", "DATETIME", notNull: true),
    ],
    "timeEntry": [
        Column("id", "TEXT", notNull: true, pk: true),
        Column("title", "TEXT", notNull: true),
        Column("startedAt", "DATETIME", notNull: true),
        Column("endedAt", "DATETIME", notNull: true),
        Column("activeSeconds", "INTEGER", notNull: true),
        Column("isBillable", "BOOLEAN", notNull: true),
        Column("notes", "TEXT", notNull: false),
        Column("createdAt", "DATETIME", notNull: true),
        Column("updatedAt", "DATETIME", notNull: true),
    ],
    "timeEntryTag": [
        Column("entryId", "TEXT", notNull: true, pk: true),
        Column("tagId", "TEXT", notNull: true, pk: true),
        Column("position", "INTEGER", notNull: true),
    ],
    "activeSession": [
        Column("id", "INTEGER", notNull: false, pk: true),
        Column("title", "TEXT", notNull: true),
        Column("firstStartedAt", "DATETIME", notNull: true),
        Column("accumulatedSeconds", "INTEGER", notNull: true),
        Column("resumedAt", "DATETIME", notNull: false),
        Column("isBillable", "BOOLEAN", notNull: true),
        Column("notes", "TEXT", notNull: false),
    ],
    "activeSessionTag": [
        Column("tagId", "TEXT", notNull: true, pk: true),
        Column("position", "INTEGER", notNull: true),
    ],
    "setting": [
        Column("key", "TEXT", notNull: true, pk: true),
        Column("value", "TEXT", notNull: true),
    ],
]

private let expectedIndexes: Set<String> = [
    "timeEntry_startedAt", "timeEntry_endedAt", "timeEntryTag_tagId",
]

/// (table, column) -> (referenced table, on delete)
private let expectedForeignKeys: Set<String> = [
    "timeEntryTag.entryId -> timeEntry.id ON DELETE CASCADE",
    "timeEntryTag.tagId -> tag.id ON DELETE CASCADE",
    "activeSessionTag.tagId -> tag.id ON DELETE CASCADE",
]

@Suite("Migration v1")
struct MigrationTests {
    /// v1 only: later migrations change these tables, and their own tests check the result.
    private func migratedDatabase() throws -> DatabaseQueue {
        let queue = try DatabaseQueue()
        try Migrations.migrator.migrate(queue, upTo: "v1")
        return queue
    }

    @Test("Creates exactly the spec's tables")
    func createsExactlyTheSpecTables() throws {
        let tables = try migratedDatabase().read { db in
            try String.fetchSet(
                db,
                sql: """
                    SELECT name FROM sqlite_master
                    WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'grdb_%'
                    """)
        }
        #expect(tables == Set(expectedColumns.keys))
    }

    @Test("Columns match the spec", arguments: expectedColumns.keys.sorted())
    func columnsMatchTheSpec(table: String) throws {
        let columns = try migratedDatabase().read { db in
            try Row.fetchAll(db, sql: "PRAGMA table_info(\(table))").map { row in
                Column(
                    row["name"], row["type"], notNull: row["notnull"] == 1,
                    default: row["dflt_value"], pk: (row["pk"] as Int) > 0)
            }
        }
        #expect(columns == expectedColumns[table])
    }

    @Test("Indexes match the spec")
    func indexesMatchTheSpec() throws {
        let indexes = try migratedDatabase().read { db in
            try String.fetchSet(
                db, sql: "SELECT name FROM sqlite_master WHERE type = 'index' AND sql IS NOT NULL")
        }
        #expect(indexes == expectedIndexes)
    }

    @Test("Foreign keys match the spec")
    func foreignKeysMatchTheSpec() throws {
        let keys = try migratedDatabase().read { db in
            var keys: Set<String> = []
            for table in expectedColumns.keys {
                for row in try Row.fetchAll(db, sql: "PRAGMA foreign_key_list(\(table))") {
                    let from: String = row["from"]
                    let target: String = row["table"]
                    let to: String = row["to"]
                    let onDelete: String = row["on_delete"]
                    keys.insert("\(table).\(from) -> \(target).\(to) ON DELETE \(onDelete)")
                }
            }
            return keys
        }
        #expect(keys == expectedForeignKeys)
    }

    @Test("Foreign keys are enforced and the schema has no violations")
    func foreignKeysAreEnforced() throws {
        let database = try migratedDatabase()
        let (enabled, violations) = try database.read { db in
            (
                try Bool.fetchOne(db, sql: "PRAGMA foreign_keys"),
                try Row.fetchAll(db, sql: "PRAGMA foreign_key_check")
            )
        }
        #expect(enabled == true)
        #expect(violations.isEmpty)
    }

    @Test("Only one active session row can exist")
    func onlyOneActiveSessionRow() throws {
        let database = try migratedDatabase()
        #expect(throws: DatabaseError.self) {
            try database.write { db in
                try db.execute(
                    sql: """
                        INSERT INTO activeSession (id, title, firstStartedAt, accumulatedSeconds, isBillable)
                        VALUES (2, 'x', '2026-12-05 10:00:00.000', 0, 1)
                        """)
            }
        }
    }

    @Test("Tag names with spaces or # are rejected by the schema too")
    func tagNameCheckConstraint() throws {
        let database = try migratedDatabase()
        for name in ["deep work", "#deepwork", ""] {
            #expect(throws: DatabaseError.self) {
                try database.write { db in
                    try db.execute(
                        sql: """
                            INSERT INTO tag (id, name, colorHex, sortOrder, createdAt)
                            VALUES (?, ?, '#ff6b35', 0, '2026-12-05 10:00:00.000')
                            """,
                        arguments: [name, name])
                }
            }
        }
    }
}
