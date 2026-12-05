# Implementation Plan: persistence

Source spec: `spec/SPEC-persistence.md` (approved 2026-12-05). Module map: `spec/capability-map.md` (module 3 of 13).
Conventions: `spec/SPEC-foundation.md`. The previous module's plan is archived in `tasks/done/`.

## Overview

Add Chrono's local storage:
- the domain models with validation;
- schema v1 through a GRDB migrator;
- four store protocols in `ChronoCore` (tags, entries, active session, settings), each with a GRDB implementation and an in-memory fake, checked by **one shared contract suite**;
- app wiring that opens the on-disk store (or in-memory, for UI tests), shows a blocking error if opening fails, and checkpoints WAL on quit;
- preview fixtures, performance tests, and the 80% coverage gate.

## Architecture Decisions

- **Vertical slice per store.** Each store task delivers the protocol, the GRDB implementation, the fake and the contract tests together, so every task finishes a fully usable store. The order follows the dependencies: entries need tags (FKs), and the active session's commit needs entries.
- **One contract suite, two implementations.** The contract tests take a factory (`() async throws -> any TagStore`). `ChronoDataTests` runs them against `GRDB*Store` on an in-memory `DatabaseQueue` and against `InMemory*Store`. The fakes live in `ChronoCore/Fakes`, so previews and view-model tests in `ChronoFeatures` can use them without importing GRDB.
- **Case-insensitive uniqueness for non-ASCII tag names.** SQLite's `COLLATE NOCASE` only folds ASCII, so `Büro` and `büro` would both pass the schema's `UNIQUE`. The stores also check uniqueness Unicode-aware (`lowercased()` comparison) **inside the write transaction**, which is race-free because SQLite has a single writer. The schema stays as approved; GRDB's custom Unicode collation would make the file unreadable for plain `sqlite3`, which `data-portability` verification may use.
- **Observation through GRDB 7's `ValueObservation.values(in:)`**, wrapped in `AsyncThrowingStream` at the store boundary, so the protocols carry no GRDB types.
- **`AppDatabase` owns opening, migrating and checkpointing.** `App/` only chooses between `.onDisk(at:)` and `.inMemory()` from `AppConfiguration`, and passes the stores into the views. If opening fails, `App` shows `StartupErrorView` from `ChronoFeatures`, which receives only the path and message, with no GRDB types.
- **Dates are stored as GRDB's default UTC text** (`YYYY-MM-DD HH:MM:SS.SSS`). It sorts lexicographically, so overlap queries are simple `<` and `>` comparisons on indexed columns.

## Dependency Graph

```
T1 Domain models + validation (ChronoCore)
 │
T2 AppDatabase + migration v1 (ChronoData)
 │
T3 TagStore ─────────┐
 │                   │
T4 EntryStore: CRUD + overlap + tag order
 │
T5 EntryStore: tag totals + observation
 │
T6 ActiveSessionStore (atomic commit, durability)
 │
T7 SettingsStore                 (only needs T2; ordered here to keep one thread of work)
 │
T8 App wiring: on-disk/in-memory, startup error, quit checkpoint
 │
T9 Preview fixtures, performance tests, coverage gate
```

## Task List

### Phase 1: Model and schema
- [x] Task 1: Domain models and validation
- [x] Task 2: AppDatabase and migration v1

### Checkpoint A: schema
- [x] `make lint test` green; schema test matches spec criterion 1; nothing differs from the spec

### Phase 2: Stores
- [x] Task 3: TagStore
- [x] Task 4: EntryStore (CRUD, overlap, tag order)
- [x] Task 5: EntryStore (tag totals, observation)
- [x] Task 6: ActiveSessionStore
- [x] Task 7: SettingsStore

### Checkpoint B: stores
- [x] Contract suite green for GRDB and the fakes; spec criteria 3–9 covered

### Phase 3: Wiring and hardening
- [x] Task 8: App wiring, startup error and quit checkpoint
- [x] Task 9: Preview fixtures, performance tests and coverage gate

### Checkpoint C: module complete
- [x] All 13 success criteria verified with evidence; human review; commit with your OK; archive to `tasks/done/`

## Risks and Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Swift 6 strict concurrency friction bridging `ValueObservation` into `AsyncThrowingStream` (Sendable records, cancellation) | Medium | Done in T5 with a focused test that emits, then cancels. Keep records `Sendable` value types. No `@unchecked Sendable` unless there's a comment explaining why it's safe (foundation rule). |
| `COLLATE NOCASE` misses non-ASCII case (`Büro` vs `büro`) | Low | A Unicode-aware check in the write transaction, plus a contract test with umlauts (see Architecture Decisions). |
| The sandbox container path differs from what's expected, or the directory isn't created | Medium | T8 resolves it through `FileManager.url(for: .applicationSupportDirectory…)` and creates `Chrono/`. Manual check: `make run`, then `ls` the container path. |
| Testing the quit checkpoint end-to-end (XCUITest's `terminate()` may skip `applicationWillTerminate`) | Low | Unit-test `AppDatabase.checkpoint()` on a temp `DatabasePool` (WAL is 0 bytes afterwards). For the app, do a manual check (⌘Q, then the WAL size) and note it in the evidence. |
| The performance thresholds (criterion 10) don't hold in Debug | Low | Measure early in T9. If missed, look at the indexes and query plans first. Loosen a threshold only with your OK. |
| Your first real `make run` creates the real database. Later schema mistakes would then need migrations instead of edits. | Medium | Nothing real is stored until the tracker exists, but a v1 created on your Mac counts as "run on real data" (foundation boundary). Review the schema at Checkpoint A **before** T8 first creates the on-disk file. |

## Open Questions

None. The spec's questions are resolved.
