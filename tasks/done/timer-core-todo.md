# Tasks: timer-core

Source: `tasks/plan.md`, `spec/SPEC-timer-core.md`. Each task is written test-first and finishes with `make check-task` green. `make check-fast` runs after every edit (hook). **No `make run` from Task 3 until Checkpoint B.**

---

## Task 0: Retired tests in the floor rule (own commit)

**Description:** Adjust the floor rule "No test made easier" in `CONSTRAINTS.md`. A test that is removed, or loses assertions, because an approved spec decision removed the behaviour it tested is allowed when it is listed in a new **Retired tests** table:

| Test (`File.swift` › test name) | Change (removed / assertion removed) | Behaviour removed | Spec decision | Date |

`scripts/floor_guard.py` reads that table and skips the listed tests in its "fewer `@Test`" and "fewer assertions" checks. It prints each newly added row as a notice, so the change stays visible, but doesn't fail on it. A row without a spec decision reference (`SPEC-….md` plus a decision id) is itself a finding. An unlisted removal still blocks. This is a constraint change: it goes in its own commit, before any timer-core code (`CLAUDE.md`).

**Acceptance criteria:**
- [x] On a scratch branch of the diff, removing an unlisted `#expect` still exits 1. Listing that test with `SPEC-timer-core.md` D8 makes it exit 0 with a notice. A row without a decision exits 1.
- [x] `CONSTRAINTS.md` explains the rule in the Floor section, and "Last reviewed" is updated.
- [x] `make check-fast` is green; the commit contains only `CONSTRAINTS.md` and `scripts/floor_guard.py`.

**Verification:** `make floor` against the three cases above; `make check-fast`
**Dependencies:** None
**Files likely touched:** `CONSTRAINTS.md`, `scripts/floor_guard.py`
**Estimated scope:** S

---

## Task 1: Time helpers, clock format, log category

**Description:** Add the three small building blocks the rest of the module uses:
- `Duration.between(_:_:)` in `ChronoCore/Time`, millisecond precision (rounded) and signed;
- `DurationFormat.clock` in `ChronoCore/Format`, which floors to whole seconds and doesn't wrap hours past 24, built on `Duration.TimeFormatStyle`;
- `LogCategory.timer`.

**Acceptance criteria:**
- [x] `Duration.between(a, b)` is exact to the millisecond for positive, negative and zero gaps, and it rounds anything below a millisecond to the nearest one. (Changed from "drops": truncating lost 1 ms to `TimeInterval` noise, e.g. 1,000 × 1.4 s gave 1,399.999 s.)
- [x] `DurationFormat.clock`: 0 s → `00:00:00`, 6,141.9 s → `01:42:21`, 90,187 s → `25:03:07` (spec criterion 12), checked with a fixed `en_US_POSIX` locale.
- [x] `LogCategory.allCases` includes `timer`, and the existing `LogCategoryTests` pass.

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoCoreTests`; `make check-fast`
**Dependencies:** Task 0
**Files likely touched:** `ChronoCore/Time/Duration+Between.swift`, `ChronoCore/Format/DurationFormat.swift`, `ChronoCore/Logging/LogCategory.swift`, `Tests/ChronoCoreTests/{DurationBetweenTests,DurationFormatTests}.swift`
**Estimated scope:** S

---

## Task 2: Pause model and entry pause validation

**Description:** Add `Pause` (`id`, `startedAt`, `endedAt`, `kind`, plus a computed `duration`) and `PauseKind` (`manual`, `idle`). Give `TimeEntry` a `pauses: [Pause]` property that defaults to empty. Extend `TimeEntry.validated()` with the spec's pause rules: the new cases `.emptyPause`, `.pausesOverlap` and `.pauseOutsideSpan`, and `activeDuration ≤ span − Σ pauses`. Pure `ChronoCore` only. The stores pass the field through but don't persist it yet (Task 4).

**Acceptance criteria:**
- [x] Each rule fails with its own case: an empty pause, overlapping pauses, a pause outside `[startedAt, endedAt]`, and too much active time once pauses are subtracted. Touching pauses and an empty `pauses` array are valid.
- [x] `validated()` sorts pauses by `startedAt`. Every existing `ModelValidationTests` test still passes unchanged.
- [x] `Pause` and `PauseKind` are `Sendable`, `Equatable` and `Codable`, and `PauseKind.allCases == [.manual, .idle]`.

**Verification:** `swift test --package-path Packages/ChronoKit --filter ModelValidationTests`; `make check-fast`
**Dependencies:** Task 1
**Files likely touched:** `ChronoCore/Model/{Pause,TimeEntry}.swift`, `Tests/ChronoCoreTests/{PauseValidationTests,ModelValidationTests}.swift`
**Estimated scope:** S

---

## Task 3: Remove billable from Tag and TimeEntry

**Description:** Remove `Tag.isDefaultBillable` and `TimeEntry.isBillable` from the models, the GRDB records and stores, `PreviewFixtures` and the tests. Start migration `"v2"` with `ALTER TABLE timeEntry DROP COLUMN isBillable` and `ALTER TABLE tag DROP COLUMN isDefaultBillable`. Pin the existing v1 schema tests to `upTo: "v1"`, and add a v2 schema test. Each billable test or assertion is kept only if what it tests still exists. Otherwise it is deleted and listed under Retired tests with D8. Known so far: `ModelValidationTests` › `defaults` loses `#expect(tag.isDefaultBillable)` and keeps its `isArchived` check.

**Acceptance criteria:**
- [x] After `"v2"`, neither `tag` nor `timeEntry` has a billable column, and existing rows keep every other value. The v1 schema tests still pass against `upTo: "v1"`.
- [x] `grep -rni billable Packages/ChronoKit/Sources --exclude-dir=Migrations` matches only `ActiveSession`, its record and its preview fixture (removed in Task 5).
- [x] `make floor` exits 0, its only notices are Retired tests rows citing D8, and the contract suites pass on `.grdb` and `.inMemory`.

**Verification:** `make check-task`; `make floor`
**Dependencies:** Task 2
**Files likely touched:** `ChronoCore/Model/{Tag,TimeEntry}.swift`, `ChronoCore/Fakes/PreviewFixtures.swift`, `ChronoData/Migrations/Migrations.swift`, `ChronoData/Stores/{GRDBTagStore,GRDBEntryStore}.swift`, `Tests/ChronoDataTests/{MigrationTests,TagStoreContractTests,EntryStoreContractTests}.swift`, `Tests/ChronoDataTests/Support/StoreKind.swift`
**Estimated scope:** M (many small edits; no new logic)

---

## Task 4: Store entry pauses

**Description:** Add `timeEntryPause` to `"v2"`: an `id` primary key, a foreign key to `timeEntry` with `ON DELETE CASCADE`, the `CHECK`s on time order and kind, and a unique index on `(entryId, startedAt)`. In `GRDBEntryStore`, `insert` and `update` replace the pause rows in the same transaction. `entry(id:)`, `entries(overlapping:)` and `observeEntries` load pauses with one `IN` query per fetch. The in-memory fake already stores whole values, so it gets only the contract tests. Add a test that `PauseKind.allCases` matches the SQL `CHECK` list (NFR MN2).

**Acceptance criteria:**
- [x] On both store kinds:
  - [x] an entry with 3 pauses round-trips exactly: order, kind, ids, and times to the millisecond;
  - [x] `update` with added, moved and removed pauses replaces them;
  - [x] deleting an entry deletes its pauses.
- [x] Spec criterion 2's entry (10:00–12:00, two pauses, 1h 25m) reads back the same from both stores.
- [x] The schema rejects a pause with `endedAt ≤ startedAt` and an unknown kind. `foreign_key_check` is empty.

**Verification:** `swift test --package-path Packages/ChronoKit --filter 'EntryStoreContractTests|MigrationTests'`; `make check-task`
**Dependencies:** Task 3
**Files likely touched:** `ChronoData/Migrations/Migrations.swift`, `ChronoData/Stores/{GRDBEntryStore,EntryPauseRecord}.swift`, `Tests/ChronoDataTests/{EntryStoreContractTests,MigrationTests}.swift`
**Estimated scope:** M

---

## Checkpoint A: entries
- [x] `make check-task` green and `make floor` clean
- [x] Entries carry pauses on both stores; tags and entries have no billable property
- [x] Coverage for `ChronoCore` and `ChronoData` is still ≥ 95%

---

## Task 5: Reshape and store ActiveSession

**Description:** Replace `accumulated`, `resumedAt` and `isBillable` with `pauses: [Pause]` and `pausedSince: Date?` (`isRunning` is computed). Add the session validation rules: pauses inside `[firstStartedAt, pausedSince ?? open]`, and `pausedSince` not before the end of the last pause. Validation keeps milliseconds; it no longer cuts to whole seconds (D6). In `"v2"`, rebuild `activeSession` (`id`, `title`, `firstStartedAt`, `pausedSince`, `notes`) and add `activeSessionPause`. The v1 row copy comes in Task 6; for now `"v2"` copies only `title`, `firstStartedAt` and `notes`. Update `GRDBActiveSessionStore`: `save` replaces the pause rows, and `load`/`observe` read them. Also update the fake, `PreviewFixtures` and the session contract tests. Session tests whose subject is gone (for example "`accumulated` can't be negative", whole-second cutting) are deleted and listed under Retired tests with D6/D10. Tests whose subject still exists (title rules, tag de-duplication, running/paused state) are adapted to the new shape.

**Acceptance criteria:**
- [x] A running session with 2 pauses and a paused session both round-trip exactly on both store kinds; saving twice still upserts the single row and replaces its pauses.
- [x] Each new session validation rule has a failing case; a session with `pausedSince` before the end of its last pause is rejected.
- [x] `grep -rni billable Packages/ChronoKit/Sources --exclude-dir=Migrations` finds nothing (spec criterion 11).
- [x] Every removed session test or assertion has a Retired tests row; `make floor` exits 0.

**Verification:** `swift test --package-path Packages/ChronoKit --filter 'ActiveSessionStoreContractTests|ModelValidationTests'`; `make check-task`; `make floor`
**Dependencies:** Task 4
**Files likely touched:** `ChronoCore/Model/ActiveSession.swift`, `ChronoCore/Fakes/PreviewFixtures.swift`, `ChronoData/Migrations/Migrations.swift`, `ChronoData/Stores/GRDBActiveSessionStore.swift`, `Tests/ChronoDataTests/ActiveSessionStoreContractTests.swift`, `Tests/ChronoCoreTests/{ModelValidationTests,PreviewFixturesTests}.swift`
**Estimated scope:** M (at the upper edge; split the record type into its own file if it nears B19)

---

## Task 6: Migration v2 from v1 fixtures

**Description:** Finish the `"v2"` copy rules for an existing v1 session:
- **running**, with paused total `P > 0`: one `manual` pause `[firstStartedAt + accumulated, resumedAt]`;
- **paused**: `pausedSince = firstStartedAt + accumulated`.

Add `MigrationTests` that build three v1 fixtures in the test (`migrate(upTo: "v1")` plus raw SQL inserts):
- (a) no session;
- (b) a running session with paused time;
- (c) a paused session with tags;

each together with entries and tags that have billable values. Then migrate them to `"v2"`. Add a full v2 schema test that compares the tables, columns, indexes, foreign keys and `CHECK`s with the spec SQL.

**Acceptance criteria:**
- [x] For each fixture, the active time before (from the v1 columns) equals the active time after (from `TimerRules`-independent arithmetic in the test), and the session's tag order survives.
- [x] Entries, tags and entry–tag order are unchanged except for the dropped columns, and `foreign_key_check` is empty (spec criterion 1).
- [x] The v2 schema test matches the spec's SQL exactly. After this task `"v2"` is frozen.

**Verification:** `swift test --package-path Packages/ChronoKit --filter MigrationTests`; `make check-task`
**Dependencies:** Task 5
**Files likely touched:** `ChronoData/Migrations/{Migrations,MigrationV2}.swift`, `Tests/ChronoDataTests/{MigrationTests,MigrationV2Tests}.swift`, `Tests/ChronoDataTests/Support/V1Fixtures.swift`
**Estimated scope:** M

---

## Task 7: Atomic commit-then-start

**Description:** Add `ActiveSessionStore.commit(_ entry:, thenStart next:)`. It inserts the entry with its pauses and replaces the session (and its pauses) with `next` in one transaction. Implement it on `GRDBActiveSessionStore` and `InMemoryActiveSessionStore`, with contract tests on both. The existing `commit(_:)` also writes the entry's pauses.

**Acceptance criteria:**
- [x] On success, the entry exists with its pauses and the session equals `next`.
- [x] Without a session it throws `.notFound`. An unknown tag in `entry` or in `next` throws `.unknownTag` and leaves the old session and every entry unchanged (spec criterion 7, storage half).
- [x] Observers of `observe()` see the old session and then `next`, with no `nil` in between.

**Verification:** `swift test --package-path Packages/ChronoKit --filter ActiveSessionStoreContractTests`; `make check-task`
**Dependencies:** Task 6
**Files likely touched:** `ChronoCore/Stores/ActiveSessionStore.swift`, `ChronoCore/Fakes/InMemoryActiveSessionStore.swift`, `ChronoData/Stores/GRDBActiveSessionStore.swift`, `Tests/ChronoDataTests/ActiveSessionStoreContractTests.swift`
**Estimated scope:** S

---

## Checkpoint B: schema v2 frozen
- [x] `make check-task` green and `make floor` clean
- [x] `"v2"` matches `SPEC-timer-core.md` exactly; spec criteria 1 and 11 pass
- [x] `make run` is allowed again: the app opens the real database and migrates it to v2. Check the log at `.notice` with `/usr/bin/log`
- [x] Human review of the migration before going on

---

## Task 8: TimerRules core

**Description:** Add `TimerRules` in `ChronoCore/Timer` as pure functions taking `now`:
- `activeDuration(of:at:)`, `start(_:at:)`, `pause(_:at:)` and `resume(_:at:)`;
- `entry(of:at:deducting:)`, which throws `.tooShort` or `.deductionExceedsActiveTime`;
- the constant `minimumCommittable = .minutes(1)`.

Pause and resume are idempotent; a zero-length pause is dropped on resume; "effective now" is clamped to the last boundary. Also add `SessionDraft`, and `TimerError` with all its cases.

**Acceptance criteria:**
- [x] Spec criterion 2 (two pauses → 1h 25m with the pauses copied), 5 (clock set backwards: no negative time, a pause starts at the last boundary) and 6 (D1: a paused session ends at `pausedSince`, without the open pause) all pass at rule level.
- [x] Criterion 8: 59 s → `.tooShort`, 60 s commits; a deduction of 45 min from 6 h gives 5h 15m; too large a deduction → `.deductionExceedsActiveTime`; a deduction that leaves under 1 min → `.tooShort`.
- [x] The committed `activeDuration` is truncated once to whole seconds and equals what `DurationFormat.clock` shows at the same instant.

**Verification:** `swift test --package-path Packages/ChronoKit --filter TimerRulesTests`; `make check-fast`
**Dependencies:** Task 7 (models); the rules don't touch the stores
**Files likely touched:** `ChronoCore/Timer/{TimerRules,SessionDraft,TimerError}.swift`, `Tests/ChronoCoreTests/Timer/TimerRulesTests.swift`
**Estimated scope:** M

---

## Task 9: Idle operations and resuming an entry

**Description:** Add `TimerRules.removeIdle(from:at:)`, which appends an `idle` pause clamped to the last boundary and to the effective now, and `splitAtIdle(from:at:)`, which returns an optional entry plus a new empty session (D7), with the under-1-min discard. Both throw `.notRunning` on a paused session. Add `resuming(_ entry:at:)`, which copies the title and tags but not the notes or pauses.

**Acceptance criteria:**
- [x] Spec criterion 9:
  - [x] the `idle` pause 11:00–11:30 gives 2 h;
  - [x] the split commits 09:00–11:00 and starts an empty session at 11:30;
  - [x] idle from 09:00:30 commits nothing;
  - [x] a paused session → `.notRunning`.
- [x] An idle start before the last boundary is clamped to it; an idle start in the future adds nothing.
- [x] Spec criterion 10 at rule level: title and tags are copied, notes and pauses are not, and the session starts at `now`.

**Verification:** `swift test --package-path Packages/ChronoKit --filter TimerRulesTests`; `make check-fast`
**Dependencies:** Task 8
**Files likely touched:** `ChronoCore/Timer/{TimerRules,TimerRules+Idle}.swift`, `Tests/ChronoCoreTests/Timer/TimerIdleRulesTests.swift`
**Estimated scope:** S

---

## Task 10: Seeded drift suite

**Description:** Add `TimerDriftTests` with a small deterministic generator: SplitMix64 with a fixed seed, written in the test target, no dependency. It builds 1,000 random sequences of start, pause, resume, removeIdle and commit, with millisecond steps from 1 ms to 3 days. It also adds the fixed 1,000-cycle case from spec criterion 3.

**Acceptance criteria:**
- [x] For every sequence:
  - [x] the committed entry passes `validated()`;
  - [x] its pauses are exactly the paused stretches, in order;
  - [x] `activeDuration` equals the truncated sum of the running stretches, computed independently in the test;
  - [x] a sequence under 1 min throws `.tooShort`.
- [x] 1,000 cycles of 1.4 s running and 0.3 s paused → 1,000 pauses and `activeDuration` = 1,400 s.
- [x] The suite runs in under 2 s and gives the same result on every run (the seed is printed in the failure message).

**Verification:** `swift test --package-path Packages/ChronoKit --filter TimerDriftTests`
**Dependencies:** Task 9
**Files likely touched:** `Tests/ChronoCoreTests/Timer/{TimerDriftTests,SeededGenerator}.swift`
**Estimated scope:** S

---

## Task 11: PauseEditing

**Description:** Add `PauseEditing` in `ChronoCore/Timer`, pure functions for a session and for an entry:
- `adding(_ interval:to:)` (kind `manual`), `updating(_ id:to:in:)` (keeps the kind) and `removing(_ id:from:)`;
- `retiming(_ entry:startedAt:endedAt:)`, which removes pauses outside the new span and clips the ones crossing it;
- an entry's active time = old active + old Σ pauses − new Σ pauses (+ the change in span when retiming).

Errors: `.pauseNotFound`; `.invalidPause(reason)`; `.tooShort` below 1 min. For a session, the span ends at `pausedSince`, or at `now` while it runs. The open pause can't be edited.

**Acceptance criteria:**
- [x] Every point of spec criterion 12 on the 10:00–12:00 entry:
  - [x] adding a pause → 1h 15m;
  - [x] an overlapping pause → `.pausesOverlap`; one past the end → `.pauseOutsideSpan`;
  - [x] moving a pause → 1h 10m; deleting one → 1h 45m;
  - [x] retiming to 10:35 → 55 min with the first pause clipped;
  - [x] an edit leaving under 1 min → `.tooShort`.
- [x] An entry with a 45 min deduction keeps the deduction across add, edit and delete. A v1 entry without pauses keeps its unplaced paused time.
- [x] On a running session, a pause ending after `now` is refused, and editing the open pause isn't possible (no API for it).

**Verification:** `swift test --package-path Packages/ChronoKit --filter PauseEditingTests`; `make check-fast`
**Dependencies:** Task 8
**Files likely touched:** `ChronoCore/Timer/PauseEditing.swift`, `Tests/ChronoCoreTests/Timer/PauseEditingTests.swift`
**Estimated scope:** M

---

## Checkpoint C: rules
- [x] `make check-task` green and `make floor` clean
- [x] Spec criteria 2–6, 8–10 and 12 proven by rule tests; drift suite green
- [x] No `Date.now`, `3600` or `String(format:` in `ChronoCore/Timer` (B3, B11, B13)

---

## Task 12: TimerService core commands and switching

**Description:** Add `actor TimerService(activeSession:time:)` with `start`, `pause`, `resume`, `toggle`, `updateDraft`, `commit(deducting:)`, `discard` and `resume(entry:)`. Each command loads the session, applies a rule and saves before returning. `PersistenceError` is mapped to `.persistence`. Starting while a session exists switches through `commit(_:thenStart:)` (D2); if the current session is under 1 min, it is discarded and the new one saved instead. Idempotent pause and resume write nothing. Each command logs at `.notice` under `LogCategory.timer`, with durations only.

**Acceptance criteria:**
- [x] Spec criterion 7 with `InMemoryStores` and `FixedTimeSource`:
  - [x] a 45 min session plus `start` → one entry and a new running session;
  - [x] an unknown tag in the new draft → nothing changes;
  - [x] a current session under 1 min is discarded.
- [x] Every command without a session throws `.noActiveSession`; double pause and double resume cause no store write (counted through an observer).
- [x] `resume(entry:)` switches like `start` (spec criterion 10).

**Verification:** `swift test --package-path Packages/ChronoKit --filter TimerServiceTests`; `make check-task`
**Dependencies:** Tasks 7, 9
**Files likely touched:** `ChronoCore/Timer/TimerService.swift`, `Tests/ChronoCoreTests/Timer/TimerServiceTests.swift`
**Estimated scope:** M

---

## Task 13: TimerService idle and pause editing commands

**Description:** Add `removeIdle(from:)`, `splitAtIdle(from:)` (through `commit(_:thenStart:)`, or discard plus save when nothing is committed), and `addPause`, `updatePause` and `removePause` on the current session (through `PauseEditing`). Each one saves before returning.

**Acceptance criteria:**
- [x] Spec criterion 9 through the service: the store holds the `idle` pause after `removeIdle`, and after `splitAtIdle` it holds the committed 09:00–11:00 entry and the empty session started at 11:30.
- [x] `addPause`, `updatePause` and `removePause` on a running session are saved at once, and `activeDuration` at a later `now` reflects them (spec criterion 12, last point).
- [x] The errors pass through typed: `.notRunning`, `.pauseNotFound`, `.invalidPause`, `.noActiveSession`.

**Verification:** `swift test --package-path Packages/ChronoKit --filter TimerServiceTests`; `make check-task`
**Dependencies:** Tasks 11, 12
**Files likely touched:** `ChronoCore/Timer/{TimerService,TimerService+Pauses}.swift`, `Tests/ChronoCoreTests/Timer/TimerServicePauseTests.swift`
**Estimated scope:** S

---

## Task 14: Durability and performance

**Description:** Add GRDB tests on a temp-dir `DatabasePool`:
- save a running session and a paused one with pauses, close the pool, reopen it with a later `FixedTimeSource`, and check the values (spec criterion 4);
- performance: each service command on GRDB in under 50 ms, including a session with 1,000 pauses;
- a one-year `entries(overlapping:)` over 10,000 entries with 3 pauses each in under 150 ms (spec criterion 14).

Record the measured numbers in `CONSTRAINTS.md` under "Measured, not yet enforced".

**Acceptance criteria:**
- [x] Reopened at `t + 9h 30m`, a running session shows 9h 30m minus its pauses, a paused one shows its paused value, and the pauses are intact.
- [x] Both performance budgets hold in Debug on this Mac. If the 1,000-pause save misses, switch to append-only pause writes (plan risk) and re-measure.
- [x] `CONSTRAINTS.md` has the new rows; `make floor` doesn't flag them.

**Verification:** `swift test --package-path Packages/ChronoKit --filter 'TimerDurabilityTests|PerformanceTests'`; `make check-task`
**Dependencies:** Task 13
**Files likely touched:** `Tests/ChronoDataTests/{TimerDurabilityTests,PerformanceTests}.swift`, `CONSTRAINTS.md`
**Estimated scope:** S

---

## Task 15: Specs, constraints and archive

**Description:** Bring the specs in line with the code:
- `SPEC-persistence.md`: the domain types table (`ActiveSession` with `pauses`/`pausedSince`, `TimeEntry.pauses`, `Pause`), the store protocol listing (`commit(_:thenStart:)`), and a short "Schema v2" pointer to `SPEC-timer-core.md`;
- `SPEC-timer-core.md`: status set to implemented;
- `capability-map.md`: timer-core marked done in the build order.

Then record the coverage and test count numbers in `CONSTRAINTS.md`, and move `tasks/plan.md` and `tasks/todo.md` to `tasks/done/timer-core-*.md`.

**Acceptance criteria:**
- [x] Every one of the 15 spec success criteria is checked off with the test that proves it, listed in the archived todo.
- [x] `make check-full` is green and `make floor` is clean.
- [x] One commit for the module (memory: simple commits), on `main`.

**Verification:** `make check-full`; read the spec diffs
**Dependencies:** Task 14
**Files likely touched:** `spec/{SPEC-persistence,SPEC-timer-core,capability-map}.md`, `CONSTRAINTS.md`, `tasks/done/timer-core-{plan,todo}.md`
**Estimated scope:** S

---

## Checkpoint D: complete
- [x] All 15 spec success criteria met; `make check-full` green
- [x] Human review before the module commit

---

## Success criteria → proving tests

All under `Packages/ChronoKit/Tests/`.

| # | Proven by |
|---|---|
| 1 | `ChronoDataTests/MigrationV2SessionTests`, `MigrationV2Tests`, `MigrationV2SchemaTests` |
| 2 | `ChronoCoreTests/Timer/TimerRulesTests › criterionTwo`; read-back on both stores: `ChronoDataTests/EntryPauseContractTests` |
| 3 | `ChronoCoreTests/Timer/TimerDriftTests › thousandCycles`, `randomSequences` |
| 4 | `ChronoDataTests/TimerDurabilityTests › running`, `paused` |
| 5 | `ChronoCoreTests/Timer/TimerRulesTests › clockSetBackwards` |
| 6 | `TimerRulesTests › pausedEndsAtPause` |
| 7 | `ChronoCoreTests/Timer/TimerServiceTests › switchCommits`, `switchFailureChangesNothing`, `switchDiscardsShort`; atomicity: `ChronoDataTests/CommitThenStartContractTests` |
| 8 | `TimerRulesTests › minimum`, `deductions`; `TimerServiceTests › tooShortAndDiscard`, `commit` |
| 9 | `ChronoCoreTests/Timer/TimerIdleRulesTests`; `TimerServicePauseTests › removeIdle`, `split`, `splitTooShort`, `errors` |
| 10 | `TimerIdleRulesTests › resumingAnEntry`; `TimerServiceTests › resumeEntry` |
| 11 | `grep -rni billable Packages/ChronoKit/Sources --exclude-dir=Migrations` finds nothing; `MigrationV2Tests` |
| 12 | `ChronoCoreTests/Timer/PauseEditingTests`; `TimerServicePauseTests › editPauses` |
| 13 | `ChronoCoreTests/DurationFormatTests` |
| 14 | `ChronoDataTests/TimerPerformanceTests` (16 ms per command, 78 ms per one-year fetch; recorded in `CONSTRAINTS.md`) |
| 15 | `make check-full`; `SPEC-persistence.md` updated to v2 |
