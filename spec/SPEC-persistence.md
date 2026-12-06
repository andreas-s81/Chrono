# Spec: persistence — V1

Status: implemented (2026-12-05). Revised 2026-12-05: notes on the later migrations the per-screen designs need; schema v1 is unchanged. Updated by `tags`: migration `"v3"` and the totals API (`SPEC-tags.md`). Updated by `schedule`: migration `"v4"`, two stores and `observeValue` (`SPEC-schedule.md`).
Module id: `persistence` (see `spec/capability-map.md`). Depends on: `foundation`.
Inherits tech stack, commands, layout, code style, testing, boundaries and Non-Functional Requirements from `spec/SPEC-foundation.md`. Only differences and additions are listed here.

## Objective

Give Chrono one local, durable, crash-safe home for its data, behind protocols, so every feature module can read and write time entries, tags, the running session and settings without knowing about SQLite.

Done looks like this:
- the app opens (or creates) its database at launch;
- every store is reachable through a `ChronoCore` protocol, backed by GRDB in production and by in-memory fakes in previews and tests;
- a running timer's state survives quit, crash and reboot;
- the schema can grow through append-only migrations without ever losing user data.

**In scope:** schema v1, the migration mechanism, the domain models, store protocols and their GRDB implementations, change observation, the database location and WAL handling, and the termination checkpoint. Also in scope: the app wiring that picks the on-disk or in-memory store, in-memory fakes with contract tests, and preview fixtures.

**Not in scope** (owned elsewhere): timer maths (`timer-core`), schedule settings shapes (`schedule`), tag budgets (`tags`), snapshots, export and restore (`data-portability`), day and tag bucketing for charts (`analytics`).

## Data Model

### Domain types (`ChronoCore/Model`)

| Type | Fields | Notes |
|---|---|---|
| `TimeEntry` | `id: UUID`, `title: String`, `startedAt: Date`, `endedAt: Date`, `activeDuration: Duration`, `notes: String?`, `tagIDs: [Tag.ID]`, `pauses: [Pause]` | Always finished. `activeDuration` excludes paused time (map interpretation 1). `pauses` are sorted, inside the span and don't overlap (v2, `SPEC-timer-core.md` D10). `tagIDs` is **ordered**. The first tag is the entry's primary tag, whose colour marks the entry in lists and the timeline. |
| `Tag` | `id: UUID`, `name: String`, `colorHex: String`, `sortOrder: Int`, `isArchived: Bool` | UUID identity with a unique, case-insensitive name (interpretation 2). The name is stored without `#`. |
| `ActiveSession` | `title: String`, `firstStartedAt: Date`, `pauses: [Pause]`, `pausedSince: Date?`, `notes: String?`, `tagIDs: [Tag.ID]` | At most one exists. `pausedSince == nil` means running; `pauses` holds the finished pauses. Only wall-clock timestamps are stored, so the state survives reboot (interpretation 4). Active time is computed, never stored (v2, `SPEC-timer-core.md` D6). |
| `Pause` | `id: UUID`, `startedAt: Date`, `endedAt: Date`, `kind: PauseKind` (`manual`, `idle`) | `endedAt > startedAt`. Added in v2 (`SPEC-timer-core.md`). |

Validation, enforced in `ChronoCore` and backed up by SQL `CHECK`s:
- `endedAt >= startedAt`
- `0 <= activeDuration <= endedAt − startedAt − Σ pauses` (v2)
- `title` is trimmed and at most 500 characters. An empty title is allowed and shown as "Untitled".
- Tag `name` is trimmed, 1–40 characters, and unique ignoring case. It contains only Unicode letters, digits, `-` and `_`, so no spaces and no `#` (resolved decision 1). Pills show it as `#name`, the sidebar as plain `name`.
- `colorHex` matches `#RRGGBB`.

### Schema v1 (GRDB `DatabaseMigrator`, migration `"v1"`)

*Superseded in part by migration `"v2"`* (`SPEC-timer-core.md`, "Schema v2"): the billable columns are dropped, `activeSession` is rebuilt with `pausedSince` in place of `accumulatedSeconds` and `resumedAt`, and the `activeSessionPause` and `timeEntryPause` tables are added. v1 below is kept as it ran, because migrations are append-only.

```sql
CREATE TABLE tag (
  id                TEXT PRIMARY KEY NOT NULL,              -- UUID string
  name              TEXT NOT NULL UNIQUE COLLATE NOCASE CHECK (length(name) BETWEEN 1 AND 40 AND name NOT GLOB '*[ #]*'),
  colorHex          TEXT NOT NULL CHECK (colorHex GLOB '#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]'),
  isDefaultBillable BOOLEAN NOT NULL DEFAULT 1,           -- dropped in v2 (billable removed)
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
  isBillable    BOOLEAN NOT NULL,                         -- dropped in v2 (billable removed)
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

CREATE TABLE activeSession (                              -- singleton: one running/paused timer
  id                 INTEGER PRIMARY KEY CHECK (id = 1),
  title              TEXT NOT NULL CHECK (length(title) <= 500),
  firstStartedAt     DATETIME NOT NULL,
  accumulatedSeconds INTEGER NOT NULL CHECK (accumulatedSeconds >= 0),
  resumedAt          DATETIME,                            -- NULL = paused
  isBillable         BOOLEAN NOT NULL,                    -- dropped in v2 (billable removed)
  notes              TEXT
);

CREATE TABLE activeSessionTag (
  tagId    TEXT PRIMARY KEY NOT NULL REFERENCES tag(id) ON DELETE CASCADE,
  position INTEGER NOT NULL
);

CREATE TABLE setting (                                    -- key/value; values are JSON (Codable)
  key   TEXT PRIMARY KEY NOT NULL,
  value TEXT NOT NULL
);
```

`activeSeconds <= span` can't be a portable column `CHECK` on dates stored as text. It is enforced in `ChronoCore` validation and covered by a test.

**Migration rules:**
- *Migration `"v4"`* (`SPEC-schedule.md`, "Schema v4") adds `targetOverride`, `holidayCountry`, `holidayYear` and `publicHoliday`.
- *Migration `"v3"`* (`SPEC-tags.md`, "Schema v3") adds `tag.shortCode`, `summary`, `kind` and `weeklyTargetSeconds`, with a unique index on `shortCode` ignoring case; `Tag` carries them as optional fields.
- Migrations are append-only and named `"v1"`, `"v2"`, …, and a migration is never edited after it has run on real data (foundation boundary).
- Later modules add their own migrations, for example tag budgets in `tags`. They register them in the single migrator in `ChronoData/Migrations/`.
- `eraseDatabaseOnSchemaChange` is **never** set, in any configuration.

**Later migrations the 2026-12-05 designs need.** The shapes are proposals; each is decided in the owning module's spec, added as the next `"vN"`, and tested against a fixture of the previous version. Listed here so nobody adds the same column twice:

| Module | Change | Source |
|---|---|---|
| `tags` | `tag`: `shortCode` (2–4 uppercase letters, optional, unique ignoring case), `summary` (description, ≤ 200 characters), `kind` (free text such as Personal, Ops, Health), `weeklyTargetSeconds` (optional) | `chrono_tags_lightweight_projects/` |
| `schedule` | Settings rows only (per-day hours, distribution, core window, break rhythm, lunch rule, idle threshold, holiday calendar and region); a `targetOverride` table (`day`, `targetSeconds`) for the timeline's daily-breakdown adjust | `chrono_schedule_workweek_settings/`, `chrono_weekly_timeline/` |
| `timer-core` | *Decided 2026-12-05, replaces the proposed `interruption` table:* `activeSessionPause` and `timeEntryPause` (`startedAt`, `endedAt`, `kind`: manual or idle), the `activeSession` rebuild, and dropping the billable columns, all in `"v2"` (see `SPEC-timer-core.md`). Exports read pauses for "Include Break & Idle Logs"; `schedule` decides whether breaks need more | `chrono_backup_export_data/` |
| `data-portability` | None: snapshot history is read from the backup folder, settings go in `setting` | `chrono_backup_export_data/` |

The money columns the tags screen shows (hourly rate) are never added (resolved decision 2).

## Store Protocols (`ChronoCore/Stores`)

```swift
public protocol EntryStore: Sendable {
    func entries(overlapping interval: DateInterval) async throws -> [TimeEntry]   // sorted by startedAt
    func entry(id: TimeEntry.ID) async throws -> TimeEntry?
    func insert(_ entry: TimeEntry) async throws
    func update(_ entry: TimeEntry) async throws                                    // bumps updatedAt
    // Revision 2026-12-06 (timeline D7): same, and in the same transaction trim the entries the saved one overlaps.
    @discardableResult func insertMakingRoom(_ entry: TimeEntry) async throws -> EntryTrimPlan
    @discardableResult func updateMakingRoom(_ entry: TimeEntry) async throws -> EntryTrimPlan
    func delete(id: TimeEntry.ID) async throws
    // Replaced by `tags` (SPEC-tags.md D4): counts and active time of the entries that START in the interval.
    func totals(startingIn interval: DateInterval?) async throws -> EntryTotalsReport              // nil = all time
    func observeTotals(startingIn interval: DateInterval?) -> AsyncThrowingStream<EntryTotalsReport, any Error>
    func observeEntries(overlapping interval: DateInterval) -> AsyncThrowingStream<[TimeEntry], any Error>
}

public protocol TagStore: Sendable {
    func tags(includeArchived: Bool) async throws -> [Tag]                          // sorted by sortOrder
    func insert(_ tag: Tag) async throws                                           // throws .duplicateTagName
    func update(_ tag: Tag) async throws
    func delete(id: Tag.ID) async throws                                           // removes it from entries too
    func reorder(_ ids: [Tag.ID]) async throws                                     // rewrites sortOrder 0…n
    func observeTags(includeArchived: Bool) -> AsyncThrowingStream<[Tag], any Error>
}

public protocol ActiveSessionStore: Sendable {
    func load() async throws -> ActiveSession?
    func save(_ session: ActiveSession) async throws                               // upsert the singleton
    func discard() async throws
    /// Inserts `entry` and deletes the active session in ONE transaction; both `commit`s also trim the entries `entry`
    /// overlaps in the same transaction (revision 2026-12-06, timeline D7).
    func commit(_ entry: TimeEntry) async throws
    /// Inserts `entry` and replaces the session with `next` in ONE transaction (v2, timer-core D2).
    func commit(_ entry: TimeEntry, thenStart next: ActiveSession) async throws
    func observe() -> AsyncThrowingStream<ActiveSession?, any Error>
}

public protocol SettingsStore: Sendable {
    func value<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey) async throws -> T?
    func setValue<T: Codable & Sendable>(_ value: T?, for key: SettingKey) async throws   // nil deletes
    // Added by `schedule`: the value now, then after every change of that key.
    func observeValue<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey) -> AsyncThrowingStream<T?, any Error>
}

// `schedule` adds TargetOverrideStore and HolidayStore to `Stores`; see `SPEC-schedule.md` "Services and ports".

public enum PersistenceError: Error, Equatable {
    case duplicateTagName(String)
    case notFound
    case invalidEntry(EntryValidationError)
    case invalidTag(TagValidationError)
    case unknownTag(Tag.ID)
    case unreadableSetting(key: String)                          // stored setting can't be read as the requested type
    case storageUnavailable(path: String, underlying: String)   // open/migrate failed; file left untouched
    case invalidTargetOverride, invalidHolidayData              // added by `schedule`
}
```

Observation streams emit the current value immediately, then again after each committed change, using GRDB `ValueObservation`. The main window and the menu-bar popover both use them, so they always agree.

## Storage and Lifecycle

- **Location:** `Application Support/Chrono/chrono.sqlite`, resolved through `FileManager` inside the sandbox container. On disk that is `~/Library/Containers/local.chrono.Chrono/Data/Library/Application Support/Chrono/`. The directory is created on first launch.
- **On disk:** `DatabasePool` with WAL (`journal_mode=wal`), `foreign_keys=ON` (GRDB default) and `busy_timeout` of 5 s. `-ChronoInMemoryStore YES` selects an in-memory `DatabaseQueue` with the same migrator (wired in `App/`).
- **Termination:** `AppDelegate.applicationWillTerminate` runs `PRAGMA wal_checkpoint(TRUNCATE)`. A failure is logged and never blocks quitting.
- **Failure at launch:** if opening or migrating fails (a corrupt file, or a newer schema than this build knows), Chrono shows a blocking alert with the file path and a Quit button. It **never** deletes, overwrites or recreates the file. Restoring from a snapshot comes later, with `data-portability`.
- **Fakes:** `ChronoCore/Fakes/InMemory*Store` are actor-based implementations of the store protocols, used by previews and view-model tests.
- **Preview fixtures:** `PreviewFixtures` reproduces the design's sample day: three tags (`deepwork`, `interface`, `engineering`), three finished entries plus one running session, so previews look like the design (`chrono_interactive_walkthrough_demo/screen.png`).

## Code Style (additions)

```swift
// ChronoData: GRDB records stay internal. Only ChronoCore domain types cross the module boundary.
struct TimeEntryRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "timeEntry"
    var id: String
    var title: String
    var startedAt: Date
    var endedAt: Date
    var activeSeconds: Int64
    var notes: String?
    var createdAt: Date
    var updatedAt: Date
}

public struct GRDBEntryStore: EntryStore {
    private let writer: any DatabaseWriter
    private let time: any TimeSource

    public func insert(_ entry: TimeEntry) async throws {
        try entry.validate()                                   // ChronoCore rule, throws .invalidEntry
        let now = time.now
        try await writer.write { db in
            try TimeEntryRecord(entry, createdAt: now, updatedAt: now).insert(db)
            try TimeEntryTagRecord.replace(for: entry, in: db)  // keeps tag order as `position`
        }
    }
}
```

- `ChronoData` exposes `AppDatabase` (opens or migrates; `.onDisk(at:)`, `.inMemory()`) and the `GRDB*Store` types. Record types are `internal`.
- SQLite constraint errors are translated into `PersistenceError` at the store boundary. A raw `DatabaseError` never reaches a view model.
- **Duplicate ids** (revision 3, 2026-12-06): inserting an entry or a tag, or committing an entry, whose id is already stored throws `PersistenceError.duplicateID(id)` and changes nothing, on GRDB and on the in-memory fakes alike. Nothing is ever overwritten by an insert.

## Testing Strategy (additions)

| Level | Location | Covers |
|---|---|---|
| Migration | `ChronoDataTests/MigrationTests` | v1 from an empty DB; the resulting schema matches the spec (tables, columns, indexes); `PRAGMA foreign_key_check` is empty. From `v2` onward, every migration is tested against a fixture DB of the previous version in `Tests/ChronoDataTests/Fixtures/`. |
| Contract | `ChronoDataTests/StoreContractTests` | **One parameterized suite runs against both the GRDB stores and the in-memory fakes**, so the fakes can't drift from the real behaviour. |
| Integration | `ChronoDataTests` | Constraint errors map to `PersistenceError`; `commit` is atomic; observation emits; a `DatabasePool` in a temp dir is in WAL mode, survives close and reopen, and the checkpoint truncates the WAL. |
| Performance | `ChronoDataTests/PerformanceTests` | 10,000 entries: a one-year overlap fetch and tag totals, measured in Debug. |
| UI smoke | `AppUITests` | Still green with `-ChronoInMemoryStore YES`. |

The **coverage gate** applies from this module on: `make coverage` exits non-zero if `ChronoCore` or `ChronoData` line coverage is below 80%.

## Boundaries (differences from foundation)

- **Always:**
  - Write every multi-row change in one transaction.
  - Translate errors at the store boundary.
  - Keep record types internal.
  - Add a contract test whenever a store method is added.
- **Ask first:**
  - Any schema change after v1 has shipped to your real data.
  - Changing the database file location or name.
  - Storing data outside SQLite, apart from `UserDefaults` for window and UI state only.
- **Never:**
  - Set `eraseDatabaseOnSchemaChange`.
  - Delete, overwrite or recreate an existing database file.
  - Expose GRDB types from `ChronoData`'s public API.

## Success Criteria

1. Migrating an empty database to v1 produces exactly the schema above, verified by a test reading `sqlite_master` and `PRAGMA table_info`. `PRAGMA foreign_key_check` is empty.
2. A normal launch (`make run`) creates `chrono.sqlite` in the container path, and `PRAGMA journal_mode` returns `wal`. A launch with `-ChronoInMemoryStore YES` creates no file, and `make test-ui` stays green.
3. The contract suite passes for both the GRDB stores and the in-memory fakes, covering every method of the four protocols.
4. Constraint mapping:
   - a duplicate tag name differing only in case throws `.duplicateTagName`;
   - the tag names `deep work`, `#deepwork`, an empty name and a 41-character name throw `.invalidTag`, while `büro` and `deep-work_2` are accepted;
   - `endedAt < startedAt`, or `activeDuration` longer than the span, throws `.invalidEntry`;
   - an entry with an unknown tag throws `.unknownTag`;
   - saving an active session twice upserts the single row.
5. Running-timer durability: save an `ActiveSession` to a temp-dir `DatabasePool`, close it, reopen it, and `load()` returns an equal value.
6. `commit` is atomic. On success the entry exists and the active session is gone. If the insert fails (for example an invalid entry), the active session is still there unchanged.
7. `entries(overlapping:)` returns entries that start before or end after the interval but overlap it, sorted by `startedAt`. Entries that only touch a boundary are excluded.
8. Deleting a tag removes it from `timeEntryTag` and `activeSessionTag`, and leaves the entries in place. Tag order on an entry round-trips exactly.
9. `observeEntries` and `observeTags` emit the initial value, then emit again within 1 s of a committed insert or update.
10. Performance (Debug, this Mac), with 10,000 entries over 2 years and 10 tags:
    - a one-year `entries(overlapping:)` call returns in under 150 ms;
    - `totals(startingIn: nil)` returns in under 50 ms;
    - inserting all 10,000 in one transaction takes under 3 s.
11. After quitting the app, `chrono.sqlite-wal` is 0 bytes or missing.
12. Opening a file filled with garbage bytes throws `.storageUnavailable`, and the file's bytes are unchanged (checked by SHA-256 before and after).
13. `make coverage` reports at least 80% for `ChronoCore` and `ChronoData`, and fails the build below that. `make lint test` is green.

## Out of Scope (Deferred)

- **Soft delete and undo history:** snapshots from `data-portability` cover recovery; undo is a UI concern for `tracker` and `timeline`.
- **Encryption (SQLCipher):** FileVault only (interpretation 6).
- ~~**Storing pause segments**~~: moved into V1 on 2026-12-05 by `timer-core` (decision D10).
- **Sync, iCloud and CloudKit:** local-first; the database never leaves the Mac (foundation boundary).

## Resolved Decisions

1. **Tag names:** one name with no spaces (Unicode letters, digits, `-`, `_`), shown as `#name` in pills and plain in the sidebar.
2. **No money anywhere in Chrono** (decided 2026-12-05, reaffirmed against the 2026-12-05 tags screen's `$120/h`): no hourly rates, currency or estimated yield, now or later. *Extended 2026-12-05 (timer-core review):* the per-entry **billable flag** and the tag's `isDefaultBillable` are removed as well. Schema v1 created them; migration `"v2"` (`SPEC-timer-core.md`) drops them, and the domain types above no longer carry them.
