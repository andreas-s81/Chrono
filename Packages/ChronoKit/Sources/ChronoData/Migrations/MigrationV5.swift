import GRDB

/// Schema v5 (spec schedule D26–D31): days marked as vacation, sick or time off in lieu.
/// Append-only like every migration: once it has run on real data it is never edited.
///
/// The kinds repeat `DayOffKind`'s raw values; `MigrationTests` asserts they agree (NFR MN2).
enum MigrationV5 {
    static func migrate(_ db: Database) throws {
        try db.execute(sql: tables)
    }

    private static let tables = """
        CREATE TABLE dayOff (
          day  TEXT PRIMARY KEY NOT NULL CHECK (day GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
          kind TEXT NOT NULL CHECK (kind IN ('vacation', 'sick', 'timeOffInLieu'))
        );
        """
}
