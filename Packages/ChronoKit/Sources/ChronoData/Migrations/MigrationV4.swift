import GRDB

/// Schema v4 (spec/SPEC-schedule.md "Schema v4"): per-day target overrides and the public-holiday cache.
/// Append-only like every migration: once it has run on real data it is never edited.
///
/// The limits repeat `ScheduleLimits.targetOverride` and `PublicHoliday.maximumNameLength`; `MigrationV4Tests`
/// asserts they agree (NFR MN2).
enum MigrationV4 {
    static func migrate(_ db: Database) throws {
        try db.execute(sql: tables)
    }

    private static let tables = """
        CREATE TABLE targetOverride (
          day           TEXT PRIMARY KEY NOT NULL CHECK (day GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
          targetSeconds INTEGER NOT NULL CHECK (targetSeconds BETWEEN 0 AND 57600)
        );

        CREATE TABLE holidayCountry (
          code TEXT PRIMARY KEY NOT NULL CHECK (code GLOB '[A-Z][A-Z]'),
          name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 200)
        );

        CREATE TABLE holidayYear (
          countryCode TEXT NOT NULL CHECK (countryCode GLOB '[A-Z][A-Z]'),
          year        INTEGER NOT NULL,
          fetchedAt   DATETIME NOT NULL,
          PRIMARY KEY (countryCode, year)
        );

        CREATE TABLE publicHoliday (
          countryCode      TEXT NOT NULL,
          year             INTEGER NOT NULL,
          day              TEXT NOT NULL CHECK (day GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
          localName        TEXT NOT NULL CHECK (length(localName) BETWEEN 1 AND 200),
          name             TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 200),
          subdivisionCodes TEXT,
          FOREIGN KEY (countryCode, year) REFERENCES holidayYear(countryCode, year) ON DELETE CASCADE
        );
        CREATE INDEX publicHoliday_country_day ON publicHoliday(countryCode, day);
        """
}
