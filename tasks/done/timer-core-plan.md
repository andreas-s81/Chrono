# Implementation Plan: timer-core

Source spec: `spec/SPEC-timer-core.md` (approved 2026-12-05). Module map: `spec/capability-map.md` (module 5 of 13).
Conventions: `spec/SPEC-foundation.md` and `CONSTRAINTS.md`. Earlier plans are archived in `tasks/done/`.

## Overview

Build the shared timer engine in four layers:
- **schema v2:** stored pauses, a rebuilt `activeSession`, billable removed;
- **pure rules:** `TimerRules` and `PauseEditing` in `ChronoCore/Timer`;
- **`TimerService`:** the actor every screen will call;
- **a new store operation:** `commit(_:thenStart:)` for switching sessions atomically.

There is no UI in this module. `tracker` and `menu-bar` wire the service in later.

## Architecture Decisions

- **Storage first, then rules, then the service.** The model and schema changes break the most code (stores, fakes, fixtures, tests), so they land first while the rest of the code base is still small. The pure rules come next, written test-first with no database. The service then only composes rules and stores.
- **Migration `"v2"` is written over several tasks but run on real data only once.** Tasks 3–6 each add to `"v2"`. To keep "never edit a migration that has run on real data" true, **don't run `make run` (the on-disk store) from Task 3 until Checkpoint B**, when `"v2"` is final. Tests and UI tests use in-memory databases, so they're unaffected.
- **v1 fixtures are built in the test, not stored as binary files.** The test migrates an empty database with `migrator.migrate(db, upTo: "v1")`, inserts the fixture rows with raw SQL (which can still set the billable columns, `accumulatedSeconds` and `resumedAt`), then migrates to `"v2"`. That is deterministic, reviewable in a diff, and fits the persistence spec's "fixture of the previous version" without checking in `.sqlite` files.
- **Existing v1 schema tests are pinned to `upTo: "v1"`.** v1 still creates those columns, so the tests still make sense: they keep checking v1, and new tests check v2.
- **A test is kept only if what it tests still exists** (decided 2026-12-05). A test or assertion whose subject an approved spec decision removed (billable: D8; `accumulated`/`resumedAt`: D6, D10) is deleted, not rewritten to keep the counts up. The floor rule "No test made easier" is adjusted for that in **Task 0**, in its own commit before any timer-core code: a new **Retired tests** table in `CONSTRAINTS.md` lists each removed test or assertion with the spec decision that removed its subject, and `scripts/floor_guard.py` skips the listed tests. Removing a test that *isn't* listed still blocks, as before.
- **Entry pauses are fetched in one query per fetch** (`WHERE entryId IN (…)`, grouped in Swift), never one query per entry, to keep the 150 ms one-year budget.
- **Pause rows are replaced, not diffed.** `save` and `update` delete and re-insert the pause rows inside the same write transaction. A session with 1,000 pauses must still save in under 50 ms (Task 14 measures it). If it doesn't, the fallback is to append only the new pause on `pause`/`resume`. That would be an implementation change only, with no contract change.
- **`ActiveSession.isBillable` stays for Tasks 3–4** and goes in Task 5 with the session rebuild, because SQLite can only drop that column by rebuilding the table. Until then, the session's flag is simply not copied into entries.
- **Logging:** `LogCategory.timer`. The service logs durations and pause counts only (NFR QA5).

## Dependency Graph

```
T0 Floor: "Retired tests" table + floor_guard support   (own commit)
 │
T1 Duration.between, DurationFormat.clock, LogCategory.timer
 │
T2 Pause + PauseKind + entry pause validation (pure)
 │
T3 Billable removed from Tag and TimeEntry (+ v2: drop 2 columns)
 │
T4 Entry pauses stored (+ v2: timeEntryPause)
 │
T5 ActiveSession reshaped and stored (+ v2: rebuild, activeSessionPause)
 │
T6 v2 from v1 fixtures (copy rules, final schema test)        ← v2 frozen
 │
T7 ActiveSessionStore.commit(_:thenStart:)
 │
T8 TimerRules core ── T9 idle ops + resuming ── T10 drift suite
 │
T11 PauseEditing
 │
T12 TimerService core ── T13 service idle + pause editing
 │
T14 Durability and performance
 │
T15 Specs, constraints, archive
```

## Task List

### Phase 0: Constraint change (own commit)
- [x] Task 0: Retired tests in the floor rule

### Phase 1: Model and storage
- [x] Task 1: Time helpers, clock format, log category
- [x] Task 2: Pause model and entry pause validation
- [x] Task 3: Remove billable from Tag and TimeEntry
- [x] Task 4: Store entry pauses

### Checkpoint A: entries
- [x] `make check-task` green; entries round-trip with pauses on both stores; no billable on tags or entries

- [x] Task 5: Reshape and store ActiveSession
- [x] Task 6: Migration v2 from v1 fixtures
- [x] Task 7: Atomic commit-then-start

### Checkpoint B: schema v2 frozen
- [x] `make check-task` green; spec criteria 1 and 11 pass; `"v2"` matches the spec SQL exactly; from here on `make run` is allowed again

### Phase 2: Rules
- [x] Task 8: TimerRules core
- [x] Task 9: Idle operations and resuming an entry
- [x] Task 10: Seeded drift suite
- [x] Task 11: PauseEditing

### Checkpoint C: rules
- [x] `make check-task` green; spec criteria 2–6, 8–10 and 12 proven at rule level

### Phase 3: Service and wrap-up
- [x] Task 12: TimerService core commands and switching
- [x] Task 13: TimerService idle and pause editing commands
- [x] Task 14: Durability and performance
- [x] Task 15: Specs, constraints and archive

### Checkpoint D: complete
- [x] All 15 spec success criteria met; `make check-full` green; human review before the single module commit

## Risks and Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| A half-written `"v2"` runs on the real database through `make run` | High: the migration could never be edited again | No `make run` from Task 3 until Checkpoint B (see Architecture Decisions); UI tests are in-memory |
| Retired tests become a loophole for dropping inconvenient tests | Med | A row must name an approved spec decision that removed the tested behaviour; adding a row is printed by `make floor` (visible, not blocking); unlisted removals still block. Reviewed at every checkpoint |
| `DROP COLUMN` fails on `tag` or `timeEntry` | Med | SQLite refuses `DROP COLUMN` for indexed, `UNIQUE` or `CHECK`-referenced columns. Neither column is any of those (checked against the v1 SQL); Task 3's migration test proves it |
| Pause fetches break the 150 ms one-year budget | Med | One `IN` query per fetch, plus an index on `(entryId, startedAt)`; Task 14 measures with 3 pauses per entry |
| Replacing 1,000 pause rows on each save is too slow | Low | Measured in Task 14; fallback is append-only writes, with no contract change |
| GRDB stores `Date` at millisecond precision, so sub-millisecond test times don't round-trip | Low | Test times use whole milliseconds; `Duration.between` works in milliseconds, so the rules and storage agree |
| Coverage dips below 95% while the old shapes are removed | Low | Each task adds its tests in the same task; `make check-task` runs the coverage gate |

## Open Questions

None. The spec's open questions were resolved in review (D7–D11).
