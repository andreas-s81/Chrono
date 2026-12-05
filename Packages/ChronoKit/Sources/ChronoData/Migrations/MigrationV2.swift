import Foundation
import GRDB

/// Schema v2 (spec/SPEC-timer-core.md "Schema v2"): stored pauses, the rebuilt `activeSession`, and the billable
/// flag removed (D8, D10). Append-only like every migration: once it has run on real data it is never edited.
enum MigrationV2 {
    static func migrate(_ db: Database) throws {
        try db.execute(sql: dropBillable)
        try db.execute(sql: entryPauses)
        let legacy = try V1Session.fetch(db)
        try db.execute(sql: rebuildSession)
        try legacy?.restore(db)
    }

    /// D8: neither column has an index or a constraint, so SQLite can drop them in place.
    private static let dropBillable = """
        ALTER TABLE timeEntry DROP COLUMN isBillable;
        ALTER TABLE tag DROP COLUMN isDefaultBillable;
        """

    /// D10: every committed entry keeps its pauses. The kind list must match `PauseKind` (a test checks it).
    private static let entryPauses = """
        CREATE TABLE timeEntryPause (
          id        TEXT PRIMARY KEY NOT NULL,
          entryId   TEXT NOT NULL REFERENCES timeEntry(id) ON DELETE CASCADE,
          startedAt DATETIME NOT NULL,
          endedAt   DATETIME NOT NULL CHECK (endedAt > startedAt),
          kind      TEXT NOT NULL CHECK (kind IN ('manual', 'idle'))
        );
        CREATE UNIQUE INDEX timeEntryPause_start ON timeEntryPause(entryId, startedAt);
        """

    /// D6, D8, D10: the session keeps its pauses instead of an accumulated total, and loses `isBillable`.
    /// SQLite can't change columns in place, so the table is rebuilt.
    private static let rebuildSession = """
        CREATE TABLE activeSession_new (
          id             INTEGER PRIMARY KEY CHECK (id = 1),
          title          TEXT NOT NULL CHECK (length(title) <= 500),
          firstStartedAt DATETIME NOT NULL,
          pausedSince    DATETIME,
          notes          TEXT
        );
        INSERT INTO activeSession_new (id, title, firstStartedAt, notes)
          SELECT id, title, firstStartedAt, notes FROM activeSession;
        DROP TABLE activeSession;
        ALTER TABLE activeSession_new RENAME TO activeSession;

        CREATE TABLE activeSessionPause (
          id        TEXT PRIMARY KEY NOT NULL,
          sessionId INTEGER NOT NULL DEFAULT 1 REFERENCES activeSession(id) ON DELETE CASCADE,
          startedAt DATETIME NOT NULL,
          endedAt   DATETIME NOT NULL CHECK (endedAt > startedAt),
          kind      TEXT NOT NULL CHECK (kind IN ('manual', 'idle'))
        );
        CREATE UNIQUE INDEX activeSessionPause_start ON activeSessionPause(sessionId, startedAt);
        """
}
