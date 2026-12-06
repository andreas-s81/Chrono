import GRDB

/// Chrono's schema history. Append-only: never edit a migration that has run on real data,
/// and never set `eraseDatabaseOnSchemaChange` (spec/SPEC-persistence.md).
enum Migrations {
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in try db.execute(sql: v1) }
        migrator.registerMigration("v2") { db in try MigrationV2.migrate(db) }
        migrator.registerMigration("v3") { db in try MigrationV3.migrate(db) }
        migrator.registerMigration("v4") { db in try MigrationV4.migrate(db) }
        migrator.registerMigration("v5") { db in try MigrationV5.migrate(db) }
        return migrator
    }

    /// Schema v1, verbatim from spec/SPEC-persistence.md.
    private static let v1 = """
        CREATE TABLE tag (
          id                TEXT PRIMARY KEY NOT NULL,
          name              TEXT NOT NULL UNIQUE COLLATE NOCASE
                            CHECK (length(name) BETWEEN 1 AND 40 AND name NOT GLOB '*[ #]*'),
          colorHex          TEXT NOT NULL
                            CHECK (colorHex GLOB '#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]'),
          isDefaultBillable BOOLEAN NOT NULL DEFAULT 1,
          sortOrder         INTEGER NOT NULL,
          isArchived        BOOLEAN NOT NULL DEFAULT 0,
          createdAt         DATETIME NOT NULL
        );

        CREATE TABLE timeEntry (
          id            TEXT PRIMARY KEY NOT NULL,
          title         TEXT NOT NULL CHECK (length(title) <= 500),
          startedAt     DATETIME NOT NULL,
          endedAt       DATETIME NOT NULL CHECK (endedAt >= startedAt),
          activeSeconds INTEGER NOT NULL CHECK (activeSeconds >= 0),
          isBillable    BOOLEAN NOT NULL,
          notes         TEXT,
          createdAt     DATETIME NOT NULL,
          updatedAt     DATETIME NOT NULL
        );
        CREATE INDEX timeEntry_startedAt ON timeEntry(startedAt);
        CREATE INDEX timeEntry_endedAt   ON timeEntry(endedAt);

        CREATE TABLE timeEntryTag (
          entryId  TEXT NOT NULL REFERENCES timeEntry(id) ON DELETE CASCADE,
          tagId    TEXT NOT NULL REFERENCES tag(id)       ON DELETE CASCADE,
          position INTEGER NOT NULL,
          PRIMARY KEY (entryId, tagId)
        );
        CREATE INDEX timeEntryTag_tagId ON timeEntryTag(tagId);

        CREATE TABLE activeSession (
          id                 INTEGER PRIMARY KEY CHECK (id = 1),
          title              TEXT NOT NULL CHECK (length(title) <= 500),
          firstStartedAt     DATETIME NOT NULL,
          accumulatedSeconds INTEGER NOT NULL CHECK (accumulatedSeconds >= 0),
          resumedAt          DATETIME,
          isBillable         BOOLEAN NOT NULL,
          notes              TEXT
        );

        CREATE TABLE activeSessionTag (
          tagId    TEXT PRIMARY KEY NOT NULL REFERENCES tag(id) ON DELETE CASCADE,
          position INTEGER NOT NULL
        );

        CREATE TABLE setting (
          key   TEXT PRIMARY KEY NOT NULL,
          value TEXT NOT NULL
        );
        """
}
