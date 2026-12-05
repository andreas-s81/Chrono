# Tasks: persistence

Source: `tasks/plan.md`, `spec/SPEC-persistence.md`. Each task finishes with `make lint test` green.

---

## Task 1: Domain models and validation

**Description:** Add `TimeEntry`, `Tag`, `ActiveSession`, `EntryValidationError`, `TagValidationError` and `PersistenceError` to `ChronoCore/Model`, with `validate()` methods that implement the spec's rules: time order, `activeDuration` within the span, title length, and tag name characters, length and `#RRGGBB` colour. Tests come first.

**Acceptance criteria:**
- [x] `endedAt < startedAt`, `activeDuration > span`, a negative duration and a 501-character title each fail with a specific `EntryValidationError`. An empty title is valid.
- [x] Tag names `deep work`, `#deepwork`, ``, `   `, and a 41-character name are invalid. `büro`, `deep-work_2` and `Engineering` are valid. Names are trimmed. `#ff6b35` is valid, while `ff6b35`, `#ff6b3` and `#gg0000` are invalid.
- [x] `ActiveSession.accumulated` can't be negative. All types are `Sendable`, `Equatable` and `Codable`.

**Verification:** `make test-unit`; `make lint`
**Dependencies:** None
**Files likely touched:** `ChronoCore/Model/{TimeEntry,Tag,ActiveSession,PersistenceError}.swift`, `Tests/ChronoCoreTests/ModelValidationTests.swift`
**Estimated scope:** M

---

## Task 2: AppDatabase and migration v1

**Description:** Add `AppDatabase` in `ChronoData`:
- `.inMemory()` uses a `DatabaseQueue`;
- `.onDisk(at: URL)` uses a `DatabasePool` in WAL mode with a 5 s busy timeout;
- `checkpoint()` runs a TRUNCATE checkpoint;
- the `DatabaseMigrator` has migration `"v1"`, exactly as the spec's SQL.

Open or migrate failures throw `PersistenceError.storageUnavailable`. `eraseDatabaseOnSchemaChange` is never set.

**Acceptance criteria:**
- [x] `MigrationTests`: after migrating, the tables, columns (name, type, nullability, default), indexes and FKs match the spec (read from `sqlite_master` and `PRAGMA table_info`, `index_list` and `foreign_key_list`). `foreign_key_check` is empty.
- [x] An on-disk temp-dir database reports `journal_mode = wal`. After `checkpoint()`, the `-wal` file is 0 bytes or missing.
- [x] Opening a temp file filled with garbage throws `.storageUnavailable`, and the file's SHA-256 is unchanged (criterion 12).

**Verification:** `make test-unit`; `make lint`
**Dependencies:** Task 1
**Files likely touched:** `ChronoData/AppDatabase.swift`, `ChronoData/Migrations/Migrations.swift`, `Tests/ChronoDataTests/{MigrationTests,AppDatabaseTests}.swift`, remove the `ChronoData/ChronoData.swift` placeholder
**Estimated scope:** M

---

## Checkpoint A: schema
- [x] `make lint test` green
- [x] Schema dumped and checked against the spec: identical. You see it again before Task 8 creates the real file on your Mac.

---

## Task 3: TagStore

**Description:** Add the `TagStore` protocol, `GRDBTagStore` (with internal `TagRecord`, a Unicode-aware uniqueness check inside the write transaction, and `reorder` rewriting `sortOrder` 0…n), `InMemoryTagStore` (an actor), and `TagStoreContractTests` run against both.

**Acceptance criteria:**
- [x] The contract covers both implementations:
  - insert and fetch, sorted by `sortOrder`;
  - `includeArchived` filtering;
  - update;
  - delete;
  - `reorder`;
  - `observeTags` emits the initial value, then emits again after a change within 1 s.
- [x] `Engineering` after `engineering`, and `BÜRO` after `büro`, throw `.duplicateTagName`. An invalid name throws `.invalidTag`. Updating a missing tag throws `.notFound`.
- [x] No GRDB type appears in `ChronoCore`. The boundary check still passes.

**Verification:** `make test-unit`; `make lint`
**Dependencies:** Task 2
**Files likely touched:** `ChronoCore/Stores/TagStore.swift`, `ChronoCore/Fakes/InMemoryTagStore.swift`, `ChronoData/Stores/GRDBTagStore.swift`, `Tests/ChronoDataTests/TagStoreContractTests.swift`
**Estimated scope:** M

---

## Task 4: EntryStore (CRUD, overlap, tag order)

**Description:** Add the `EntryStore` protocol with the CRUD and overlap methods (Task 5 adds totals and observation, so there are no stubs in between), `GRDBEntryStore` with `TimeEntryRecord` and `TimeEntryTagRecord` (tag order kept as `position`, `updatedAt` bumped on update), `InMemoryEntryStore`, and `EntryStoreContractTests`.

**Acceptance criteria:**
- [x] `entries(overlapping:)` returns entries that cross either edge of the interval or contain it, sorted by `startedAt`. An entry that ends exactly at the interval start, or starts exactly at its end, is excluded (criterion 7).
- [x] Tag order round-trips (`[c, a, b]` stays `[c, a, b]`). An unknown tag throws `.unknownTag`. An invalid entry throws `.invalidEntry`, and nothing is written.
- [x] Deleting a tag removes it from entries but keeps the entries (criterion 8, entry side). Deleting an entry cascades to its `timeEntryTag` rows.

**Verification:** `make test-unit`; `make lint`
**Dependencies:** Task 3
**Files likely touched:** `ChronoCore/Stores/EntryStore.swift`, `ChronoCore/Fakes/InMemoryEntryStore.swift`, `ChronoData/Stores/GRDBEntryStore.swift`, `Tests/ChronoDataTests/EntryStoreContractTests.swift`
**Estimated scope:** M

---

## Task 5: EntryStore (tag totals, observation)

**Description:** Add `totalActiveDuration(byTagIn:)` (an SQL `SUM` grouped by tag; `nil` means all time; with an interval, only entries overlapping it are counted, using their full `activeSeconds`, because per-day splitting belongs to `analytics`) and `observeEntries(overlapping:)` (`ValueObservation` wrapped in `AsyncThrowingStream`, with cancellation). Implement both in the fake and the contract.

**Acceptance criteria:**
- [x] With 3 tags and 5 entries, including one with two tags and one with none, totals per tag are correct for all time and for an interval. Tags with no entries are missing from the result, not zero.
- [x] `observeEntries` emits the initial value, emits again within 1 s of an insert or update, and stops cleanly when the consuming task is cancelled (no leaked observation, checked with a cancellation test).
- [x] The build is warning-free under strict concurrency, with no `@unchecked Sendable` lacking a comment explaining why it's safe.

**Verification:** `make test-unit`; `make lint`
**Dependencies:** Task 4
**Files likely touched:** `ChronoCore/Stores/EntryStore.swift`, `ChronoCore/Fakes/InMemoryEntryStore.swift`, `ChronoData/Stores/GRDBEntryStore.swift`, `ChronoData/Stores/Observation+Stream.swift`, `Tests/ChronoDataTests/EntryStoreContractTests.swift`
**Estimated scope:** M

---

## Task 6: ActiveSessionStore

**Description:** Add the `ActiveSessionStore` protocol, `GRDBActiveSessionStore` (singleton row with `id = 1`, ordered `activeSessionTag`; `commit` inserts the entry and deletes the session in **one** transaction), `InMemoryActiveSessionStore`, and contract tests.

**Acceptance criteria:**
- [x] `save` twice upserts the single row. `load` returns `nil` when nothing is saved. `discard` removes the row and its tags. `observe` emits on save, discard and commit.
- [x] `commit` is atomic. On success the entry exists and `load()` is `nil`. With an invalid entry, it throws `.invalidEntry` and the session is unchanged (criterion 6).
- [x] Durability: save to a temp-dir `DatabasePool`, close it, open a new `AppDatabase` on the same file, and `load()` returns an equal session (criterion 5). Deleting a tag removes it from the active session (criterion 8, session side).

**Verification:** `make test-unit`; `make lint`
**Dependencies:** Task 5 (commit writes entries)
**Files likely touched:** `ChronoCore/Stores/ActiveSessionStore.swift`, `ChronoCore/Fakes/InMemoryActiveSessionStore.swift`, `ChronoData/Stores/GRDBActiveSessionStore.swift`, `Tests/ChronoDataTests/ActiveSessionStoreContractTests.swift`
**Estimated scope:** M

---

## Task 7: SettingsStore

**Description:** Add the `SettingsStore` protocol with a typed `SettingKey` (a `RawRepresentable` string; modules add keys later), `GRDBSettingsStore` (JSON-encoded `Codable` values), `InMemorySettingsStore`, and contract tests.

**Acceptance criteria:**
- [x] Round-trips a `String`, an `Int`, a `Bool` and a nested `Codable` struct. A missing key returns `nil`. Setting `nil` deletes the key.
- [x] Reading a key with the wrong type throws an error rather than returning `nil`, so a bad read never looks like "not set".

**Verification:** `make test-unit`; `make lint`
**Dependencies:** Task 2
**Files likely touched:** `ChronoCore/Stores/SettingsStore.swift`, `ChronoCore/Fakes/InMemorySettingsStore.swift`, `ChronoData/Stores/GRDBSettingsStore.swift`, `Tests/ChronoDataTests/SettingsStoreContractTests.swift`
**Estimated scope:** S

---

## Checkpoint B: stores ✅ (2026-12-05)
- [x] `make lint test` green: 56 data tests and 31 core tests, stable across 5 runs. Every method of the four protocols has a contract test that runs against both implementations (criterion 3):
  - TagStore: `tags`, `insert`, `update`, `delete`, `reorder`, `observeTags`
  - EntryStore: `entries(overlapping:)`, `entry(id:)`, `insert`, `update`, `delete`, `totalActiveDuration`, `observeEntries`
  - ActiveSessionStore: `load`, `save`, `discard`, `commit`, `observe`
  - SettingsStore: `value`, `setValue`
- [x] Criteria 4–9 covered by named tests:
  - 4: `namesAreUniqueIgnoringCase` (including `büro`/`BÜRO` and `Ärger`/`ärger`), `invalidTagsAreRejected`, `invalidEntryIsRejected`, `unknownTagIsRejected`, `savingAgainReplaces`, `onlyOneActiveSessionRow`, and the core `TagValidationTests`
  - 5: `ActiveSessionDurabilityTests.sessionSurvivesReopen`
  - 6: `commitIsAtomicOnSuccess`, `commitIsAtomicOnFailure`, `commitWithoutSessionThrows`
  - 7: `overlapQuery`, `equalStartTimesHaveStableOrder`
  - 8: `deletingTagKeepsEntries`, `deletingTagUpdatesSession`, `insertedEntryReadsBack` (tag order)
  - 9: `observationEmitsChanges` (tags and entries) and `observationEmits` (session), each under 1 s; `cancellingEndsObservation`
- Extra, beyond the plan:
  - `StorageFormatTests` guards ids being stored as TEXT.
  - `PersistenceError.unreadableSetting(key:)` was added and recorded in the spec.

---

## Task 8: App wiring, startup error and quit checkpoint

**Description:** In `App/`:
- resolve `Application Support/Chrono/chrono.sqlite` through `FileManager` (inside the sandbox container) and create the folder;
- open `AppDatabase.onDisk`, or `.inMemory()` when `-ChronoInMemoryStore YES` is passed;
- build the four stores and inject them (an `AppDependencies` value in the environment);
- if opening fails, show `StartupErrorView` (in `ChronoFeatures/Shell`; it shows the path and message and has a Quit button) instead of `RootView`;
- `AppDelegate.applicationWillTerminate` calls `checkpoint()`, logging failures through `os.Logger`.

**Acceptance criteria:**
- [x] `make run` creates `~/Library/Containers/local.chrono.Chrono/Data/Library/Application Support/Chrono/chrono.sqlite`, and `sqlite3 <file> 'PRAGMA journal_mode'` prints `wal` (criterion 2).
- [x] `make test-ui` stays green, and no database file is created by the UI test run (checked by the file's modification time before and after).
- [x] After ⌘Q, `chrono.sqlite-wal` is 0 bytes or missing (criterion 11, manual). `StartupErrorView` has a `#Preview` and a view-model test for its message.

**Verification:** `make lint test`; `make run` plus the two manual checks above
**Dependencies:** Tasks 3–7, Checkpoint A reviewed
**Files likely touched:** `App/ChronoApp.swift`, `App/AppDelegate.swift`, `App/AppDependencies.swift`, `ChronoFeatures/Shell/StartupErrorView.swift`, `Tests/ChronoFeaturesTests/StartupErrorTests.swift`
**Estimated scope:** M

---

## Task 9: Preview fixtures, performance tests and coverage gate

**Description:**
- Add `PreviewFixtures` in `ChronoCore/Fakes`: the design's sample day, with tags `deepwork`, `interface` and `engineering`, the three finished entries from `screen.png`, and a running session for "Refactoring telemetry ingestion pipeline & unit test suite". A helper fills the in-memory stores with it.
- Add `PerformanceTests`: 10,000 entries over 2 years with 10 tags.
- Make `scripts/coverage.sh` fail below 80% for `ChronoCore` and `ChronoData`.

**Acceptance criteria:**
- [x] Fixture data passes validation, and a test checks it loads into all four fakes.
- [x] Criterion 10 (Debug, this Mac):
  - a one-year overlap fetch takes under 150 ms;
  - all-time tag totals take under 50 ms;
  - the 10,000-row insert transaction takes under 3 s.

  The measured times are recorded in the evidence.
- [x] `make coverage` exits non-zero below 80%, which is shown by temporarily lowering the threshold to 101 and confirming it fails. It currently reports at least 80% for both targets (criterion 13).

**Verification:** `make lint test coverage`
**Dependencies:** Task 8
**Files likely touched:** `ChronoCore/Fakes/PreviewFixtures.swift`, `Tests/ChronoDataTests/PerformanceTests.swift`, `Tests/ChronoCoreTests/PreviewFixturesTests.swift`, `scripts/coverage.sh`
**Estimated scope:** M

---

## Checkpoint C: module complete
- [x] All 13 success criteria in `spec/SPEC-persistence.md` checked off with evidence (2026-12-05):
  1. `MigrationTests`: tables, columns, indexes and FKs exactly as the spec; `foreign_key_check` empty.
  2. `make run` log: `Opened database at ~/Library/Containers/local.chrono.Chrono/Data/Library/Application Support/Chrono/chrono.sqlite (journal_mode=wal)`. The UI test run logged only `:memory:`, and `make test-ui` is green.
  3. Contract suites for all four stores, run against GRDB and the fakes (see Checkpoint B).
  4. `namesAreUniqueIgnoringCase`, `invalidTagsAreRejected`, `invalidEntryIsRejected`, `unknownTagIsRejected`, `savingAgainReplaces`, `onlyOneActiveSessionRow`.
  5. `sessionSurvivesReopen`.
  6. `commitIsAtomicOnSuccess`, `commitIsAtomicOnFailure`.
  7. `overlapQuery`.
  8. `deletingTagKeepsEntries`, `deletingTagUpdatesSession`, tag order in `insertedEntryReadsBack`.
  9. `observationEmitsChanges` and `observationEmits`, each under 1 s.
  10. `PerformanceTests` (Debug): insert 10,000 in 0.60 s (budget 3 s), one-year fetch of 5,000 entries in 36 ms (budget 150 ms), tag totals in 7.6 ms (budget 50 ms).
  11. After your ⌘Q, the log shows `Checkpoint (truncate) done: 0 of 0 WAL frames copied, WAL truncated`.
  12. `garbageFileIsLeftUntouched` (same SHA-256 before and after), plus `newerSchemaIsRefused`.
  13. `make coverage`: ChronoCore 97.5%, ChronoData 99.2%. `COVERAGE_MIN=101` makes it fail (exit 2). `make lint test` is green.
- [x] Human review; committed with your OK
- [x] Mark the spec implemented; move `tasks/plan.md` and `tasks/todo.md` to `tasks/done/persistence-*.md`
