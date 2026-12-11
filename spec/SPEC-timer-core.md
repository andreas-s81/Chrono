# Spec: timer-core — V1

Status: implemented.
Module id: `timer-core` (see `spec/capability-map.md`). Depends on: `persistence`.
Inherits tech stack, commands, layout, code style, testing, boundaries and Non-Functional Requirements from `spec/SPEC-foundation.md`. Only differences and additions are listed here.

## Objective

Give Chrono one timer engine that every screen shares. It keeps exact time across pauses, sleep, quit, crash and reboot, it **records every pause**, and only one timer can run at a time. Each change to the timer is saved before the command returns, so nothing in memory is ever the only copy.

Users: `tracker` (hero clock, Pause / Log Entry, resume-entry), `menu-bar` (live ticker, Pause / Stop / Discard), `schedule` (idle prompt, lunch deduction), and later `timeline` (gaps inside a block) and `data-portability` (pause and idle logs in exports). None of them does timer maths of its own.

Done looks like this:
- start, pause, resume, edit, commit, discard and resume-a-past-entry work through one `TimerService`, against the GRDB store and the in-memory fake;
- every pause of a session is stored with its start, end and kind, and becomes part of the committed entry;
- pauses can be **added, edited and deleted by hand**, on the running or paused session and on any committed entry, and the active time follows;
- the active time shown and committed equals the span minus the pauses, however many pauses there were;
- a running timer keeps counting through sleep, quit and reboot. A paused one stays paused at the same value;
- `schedule` can remove an idle interval from a session or split the session at it without knowing how sessions are stored.

**In scope:** the timer state machine (pure `ChronoCore`), `TimerService`, pause storage for the active session and for entries, the rules for editing pauses by hand (and for moving an entry's start or end around its pauses), the clock format for the hero clock and the menu bar ticker, migration `"v2"`, removing the billable flag from the domain models, a new atomic store operation for switching sessions, and the `timer` log category.

**Not in scope** (owned elsewhere): every view, keyboard shortcut and menu handler (`tracker`, `menu-bar`; the shell's Timer menu items stay disabled until `tracker` registers them). Also out of scope: detecting idle time, the idle threshold and prompt, and deciding a lunch deduction (`schedule`); the entry editor and undo (`tracker`); manual entries (`tracker`, `timeline`); drawing pauses (`timeline`); exporting them (`data-portability`); the pause list UI, which `tracker`'s entry editor and `timeline`'s inspector show and which calls the rules below.

## Decisions taken in this spec

| # | Question | Decision |
|---|---|---|
| D1 | Where does a paused session end when committed? | **At the moment it was last paused** (`pausedSince`). The entry spans `firstStartedAt → pausedSince`, so the timeline block doesn't cover the time after the pause. |
| D2 | Start (or resume a past entry) while a session exists? | **Switch:** commit the current session and start the new one in **one transaction**. A current session shorter than the minimum (D9) is discarded instead, because there is nothing to keep. |
| D3 | Quit or shutdown with a running timer? | **It keeps running.** It counts through the quit the same way it counts through sleep (map interpretation 4). Nothing happens at termination. |
| D4 | Who owns idle handling? | **timer-core provides the operations** (`removeIdle`, `splitAtIdle`). `schedule` owns detection, the threshold and the prompt. Idle time removed from a session is stored as a pause of kind `idle` (D10). This confirms map interpretation 4 for timer-core. |
| D5 | What does "drift-free" mean? | Active time is **computed from saved wall-clock timestamps** (`TimeSource`), never counted by ticks. `ContinuousClock` doesn't survive a reboot, so it isn't used. If the clock goes backwards, the running part counts as 0 and never goes negative. |
| D6 | Precision | Nothing is accumulated. Active time = span − sum of pauses, computed from timestamps stored at millisecond precision, so pausing never rounds. A committed entry's `activeDuration` is truncated **once** to whole seconds, the same value the clock showed. The store keeps a time by cutting it to the millisecond, and reads it back with a little floating-point noise, so a sub-millisecond `Date.now` never comes back equal. Two rules follow: the clock (`SystemTimeSource`) hands out times **a tenth of a millisecond into their millisecond**, so the store's cut lands on the same millisecond the command computed with (span and active time agree before and after saving); and every command returns the session **as the store reads it back**, so the value a screen holds equals what the next observation delivers and `expecting:` checks never fail on precision. |
| D7 | What follows `splitAtIdle`? | **An empty session** (no title, no tags, no notes) started at the return time. The user names the new work; it isn't assumed to continue. |
| D8 | Billable flag | **Removed from Chrono.** No `isBillable` on entries or sessions, no `isDefaultBillable` on tags. Migration `"v2"` drops the three v1 columns; `TimeEntry`, `Tag` and `ActiveSession` lose the fields. The capability map (interpretation 3) says the same. |
| D9 | Minimum length of an entry | **1 minute** (`TimerRules.minimumCommittable = .minutes(1)`). A commit with less active time is refused with `.tooShort`, and the UI offers Discard. A switch or split discards a shorter session instead of committing it. |
| D10 | Store the pauses? | **Yes.** The session and every entry carry their pauses as `[Pause]` (start, end, kind). Kinds in V1: `manual` (the user paused) and `idle` (removed through `removeIdle`). |
| D11 | Edit pauses by hand? | **Yes:** add, edit (start, end) and delete finished pauses on the session and on entries. A pause added by hand has kind `manual`; editing keeps the kind. The open pause (`pausedSince`) isn't edited: Resume ends it. Each pause gets an `id` so an editor can address it. An editor's Save applies all its pause changes at once and the **final** list is checked once: a set of edits that is valid in the end is never refused for a state in between. `splitAtIdle` and `removeIdle` take `expecting:` too, so an idle answer can't act on a session that started after the question was asked. |
| D12 | Edit the start of the session? | **Yes**, while it runs or is paused. `TimerRules.movingStart(of:to:at:)`: the new start is not after `now` (`.startInFuture`) and, for a paused session, before the open pause (`.startAfterEnd`); earlier or later by any distance. A pause wholly before the new start is dropped and one crossing it is clipped, as `PauseEditing.retiming` does for an entry; moving earlier changes no pause. The new `firstStartedAt` **is** the session's new name: every older `expecting:` token is refused with `.sessionChanged`. A pending idle question stays while the new start is still before the idle time (the answer reads the session when it is given) and is dropped otherwise (schedule D11); reminders are planned again from the new start (schedule D13). `TimerService.moveStart(to:expecting:)` saves once and logs at `.notice`; `SessionEdit.startedAt` applies a new start with the pause edits in one turn (earlier first, so a pause added before the old start fits; later last, so pause edits address the pauses the editor showed). No migration and no separate session id. |

## Domain Model

The foundation spec assigns the active-session store to timer-core. This module also adds pauses to `TimeEntry`, so it changes `EntryStore`'s GRDB implementation and fake too. `SPEC-persistence.md` is updated to the v2 shapes when this module is implemented.

### `Pause` (`ChronoCore/Model`)

```swift
/// A stretch of wall-clock time inside a session or entry that doesn't count as active time.
public struct Pause: Identifiable, Sendable, Equatable, Codable {
    public var id: UUID
    public var startedAt: Date
    public var endedAt: Date
    public var kind: PauseKind
}

/// Why the time didn't count. Stored as its raw value; a new kind needs a migration (SQL `CHECK`).
public enum PauseKind: String, Sendable, Codable, CaseIterable {
    case manual   // the user pressed Pause
    case idle     // removed after the idle prompt (`removeIdle`)
}
```

### `ActiveSession` (changed)

```swift
public struct ActiveSession: Sendable, Equatable, Codable {
    public var title: String
    public var firstStartedAt: Date
    public var pauses: [Pause]        // finished pauses, sorted; replaces `accumulated`
    public var pausedSince: Date?     // nil = running; the open pause, always `manual`; replaces `resumedAt`
    public var notes: String?
    public var tagIDs: [Tag.ID]

    public var isRunning: Bool { pausedSince == nil }
}
```

### `TimeEntry` (changed)

`TimeEntry` gains `pauses: [Pause]` (sorted, possibly empty) and loses `isBillable`. `Tag` loses `isDefaultBillable` (D8).

### Validation (added to `validated()`, new `EntryValidationError` cases)

For a session, the *end* is `pausedSince` if set; otherwise it is open. For an entry, it is `endedAt`.
- Each pause has `endedAt > startedAt` (`.emptyPause`). Zero-length pauses are never stored: they are dropped when a pause closes.
- Pauses are sorted by start and don't overlap. Touching is allowed (`.pausesOverlap`).
- Every pause lies within `[start, end]` (`.pauseOutsideSpan`). A session's `pausedSince` is not earlier than the end of its last pause.
- Entry: `activeDuration ≤ span − Σ pauses` (`.activeDurationExceedsSpan`, already exists). It is "≤" and not "=" because a v1 entry has no stored pauses, and an entry stored with an unplaced lunch deduction keeps it.

### Timer rules (`ChronoCore/Timer`, pure and `Sendable`)

`TimerRules` is a set of pure functions over `ActiveSession` and an injected `now: Date`. They do no I/O and read no clock (NFR AR3). *Last boundary* = the end of the last pause, or `firstStartedAt` if there is none. *Effective now* = `max(now, last boundary)`, so a clock set backwards never yields negative time.

| Operation | Precondition | Result |
|---|---|---|
| `activeDuration(at: now)` | — | (`pausedSince` ?? effective now) − `firstStartedAt` − Σ pauses |
| `start(draft, at: now)` | — | new session: `firstStartedAt = now`, no pauses, running |
| `pause(at: now)` | running | `pausedSince = effective now` |
| `resume(at: now)` | paused | appends `Pause(pausedSince, max(now, pausedSince), .manual)` unless it has zero length; `pausedSince = nil` |
| `entry(at: now, lunch: p)` | `p` (optional) lies inside the span (`.invalidPause(.pauseOutsideSpan)`), and the active time with it ≥ `minimumCommittable` | `TimeEntry` with `startedAt = firstStartedAt`, `endedAt` = `pausedSince` when paused and effective now when running, `pauses` copied with `p` added as a `manual` pause that absorbs the pauses it overlaps, `activeDuration` = span − pauses, **truncated to whole seconds**; title, tags and notes copied. The open pause is not copied: it lies after `endedAt` |
| `removeIdle(from: idleStart, until: returned, at: now)` | running | appends `Pause(max(idleStart, last boundary), min(returned, effective now), .idle)` unless it has zero length; keeps running. `returned` defaults to `now` |
| `splitAtIdle(from: idleStart, resumingAt: returned, at: now)` | running | the entry for the session ended at `max(idleStart, last boundary)` (as if paused there), plus a new **empty** session started at the return time (D7): `returned`, kept between that end and `now`, and `now` by default. If the part before that point is shorter than `minimumCommittable`, there is no entry: the old session is discarded and the empty one starts |
| `ended(at: end, now: now)`, `entry(endingAt: end, at: now, lunch: p)` | `end` ≥ `firstStartedAt` | the session as if paused at `min(end, end of span)`: pauses after it dropped, one crossing it clipped (id and kind kept); the entry is `entry` of that session. `TimerService.commit(endingAt:lunch:expecting:)` saves it (automation D6: "Stop at 18:30") |
| `resuming(entry, at: now)` | — | new session with the entry's title and tags (not its notes or pauses), starting `now` |
| `activeDuration(of: entry, upTo: moment)` | — | what a committed entry had counted by `moment`: `moment` − `startedAt` less the paused time before `moment`, between 0 and the entry's `activeDuration`; from `endedAt` on, the whole `activeDuration` |

**Answering late.** The idle prompt may be answered minutes after the user is back, so both idle operations take the return time. Without it, `removeIdle` would also drop the work done since returning, and `splitAtIdle` would start the new session at the answer instead of "at the return time" (D7).

Pause and resume are **idempotent**: pausing a paused session or resuming a running one returns it unchanged and writes nothing, so a double press in the window and the menu bar is harmless. Both idle operations throw `.notRunning` on a paused session: paused time never counts, so there is nothing to remove.

### Editing pauses by hand (`ChronoCore/Timer`, pure)

`PauseEditing` holds pure functions over a session or an entry. Each returns a new, validated value or throws. Nothing is written until the caller saves: `TimerService` for the session, `EntryStore.update` for an entry.

| Operation | Rule |
|---|---|
| `applying(removed:, changed:, added:, to:)` | Deletes, moves and adds pauses together, then checks the final list once, so a set of changes that is valid in the end is never refused for a state in between. Every pause must lie within the span (session: `firstStartedAt` … `pausedSince`, or `now` while running) and must not overlap another; touching is allowed. A moved pause keeps its id and kind, an added one is `manual`, and a deleted one's time counts as active again. The session's open pause can't be edited: Resume ends it |
| `retiming(entry, startedAt:, endedAt:)` | Moves an entry's start or end (for the entry editor). Pauses wholly outside the new span are removed and pauses crossing it are clipped, so the editor never has to fix pauses itself |

**Active time after an edit.** A session's active time is always computed, so it follows automatically. An entry's `activeDuration` changes by exactly the change in total paused time: new active = old active + old Σ pauses − new Σ pauses (for `retiming`, plus the change in span). That keeps an older entry's unplaced deduction or a v1 entry's unplaced paused time as it was. An edit that would leave less than `minimumCommittable` (D9) is refused with `.tooShort`. A removed or moved pause whose id is unknown throws `.pauseNotFound`. A pause outside the span or overlapping another throws `.invalidPause` with the validation reason.

### `TimerService` (`ChronoCore/Timer`, `actor`)

```swift
/// What the user types before or while a timer runs. Validated like an entry (title ≤ 500, tags unique).
public struct SessionDraft: Sendable, Equatable {
    public var title: String
    public var tagIDs: [Tag.ID]
    public var notes: String?
}

/// The one entry point that changes the active session. Every command loads the session, applies a
/// `TimerRules` function and saves the result before returning (NFR QA4). The actor serialises commands from
/// the main window and the menu bar.
public actor TimerService {
    public init(activeSession: any ActiveSessionStore, time: any TimeSource)

    public func start(_ draft: SessionDraft) async throws(TimerError) -> ActiveSession     // switches (D2)
    public func pause() async throws(TimerError) -> ActiveSession
    public func resume() async throws(TimerError) -> ActiveSession
    public func toggle() async throws(TimerError) -> ActiveSession                          // pause ⇄ resume
    public func updateDraft(_ draft: SessionDraft) async throws(TimerError) -> ActiveSession // title, tags, notes
    public func commit(lunch: Pause? = nil) async throws(TimerError) -> TimeEntry
    public func discard() async throws(TimerError)
    public func resume(entry: TimeEntry) async throws(TimerError) -> ActiveSession          // switches (D2)
    public func removeIdle(from idleStart: Date, until returned: Date? = nil) async throws(TimerError) -> ActiveSession
    public func splitAtIdle(from idleStart: Date, resumingAt returned: Date? = nil) async throws(TimerError)
        -> (committed: TimeEntry?, next: ActiveSession)

    // D11: the editor's Save, finished pauses of the current session included
    public func apply(_ edit: SessionEdit) async throws(TimerError) -> ActiveSession
}

public enum TimerError: Error, Equatable, Sendable {
    case noActiveSession                         // pause, resume, toggle, update, commit, discard, idle ops
    case notRunning                              // idle ops on a paused session
    case tooShort(minimum: Duration)             // commit below `minimumCommittable` (D9): offer Discard instead
    case pauseNotFound                           // D11: no pause with that id
    case invalidPause(EntryValidationError)      // D11: outside the span, overlapping, or empty
    case invalidEntry(EntryValidationError)      // D11: retiming to an end before the start
    case sessionChanged                          // the session the caller meant has ended or been replaced
    case persistence(PersistenceError)
}
```

**Guarding against a stale view:**
- **One command at a time.** Swift actors are reentrant: while one command waits for the store, another could read the session before the first saved it, and be overwritten. Each command takes a turn, and the next starts only after it finished.
- **Naming the session.** A view that was opened on one session must not act on its successor. `updateDraft`, `commit(lunch:)` and `discard` take an optional `expecting: Date` (the session's `firstStartedAt`); if the current session is another or none, they throw `.sessionChanged` and change nothing.
- **`apply(_ edit: SessionEdit)`**: the editor's Save for the current session: new title, tags and notes plus pauses removed, changed and added, for the session named by `edit.session`, in one turn and one save. All or nothing.

Screens **read** the session from `ActiveSessionStore.observe()`, the single source of truth, and display `TimerRules.activeDuration(at:)` inside a `TimelineView(.periodic(from:by: .seconds(1)))` (NFR AR7, owned by `tracker` and `menu-bar`). `TimerService` keeps no copy of the session between commands. It is the only writer of the active session (boundary below).

### Store changes

`ActiveSessionStore` gets one new method:

```swift
/// Inserts `entry` and replaces the session with `next` in ONE transaction. Throws `.notFound` without a
/// session; `.invalidEntry` or `.unknownTag` for a bad entry or session, leaving everything unchanged.
func commit(_ entry: TimeEntry, thenStart next: ActiveSession) async throws
```

It is used by switching (D2) and by `splitAtIdle`. The other existing methods change too:
- `ActiveSessionStore.save` replaces the session's pause rows in the same transaction.
- `commit` and `commit(_:thenStart:)` write the entry's pauses.
- `EntryStore.insert` and `update` replace the entry's pause rows in the same transaction.
- `entry(id:)`, `entries(overlapping:)` and `observeEntries` return entries with their pauses: one extra query per fetch, keyed by entry id, never one per entry.

All of this is implemented on the GRDB stores and the in-memory fakes, and covered by the parameterised contract suites.

### Clock format (`ChronoCore/Format`)

`DurationFormat.clock` formats an active duration as `HH:MM:SS`, with hours past 24 not wrapped (`25:03:07`), and drops the fraction (it floors). It is built on `Duration.TimeFormatStyle` (NFR MN6). `tracker` and `menu-bar` both use it, so the clock and the committed entry always agree (D6).

## Schema v2 (migration `"v2"`)

```sql
-- Session: rebuilt, because SQLite can't change columns in place.
CREATE TABLE activeSession_new (
  id             INTEGER PRIMARY KEY CHECK (id = 1),
  title          TEXT NOT NULL CHECK (length(title) <= 500),
  firstStartedAt DATETIME NOT NULL,
  pausedSince    DATETIME,                          -- NULL = running
  notes          TEXT                               -- accumulatedSeconds, resumedAt, isBillable not copied
);
-- copy the v1 row, if any (rules below), then:
DROP TABLE activeSession;
ALTER TABLE activeSession_new RENAME TO activeSession;

CREATE TABLE activeSessionPause (
  id        TEXT PRIMARY KEY NOT NULL,              -- UUID string (D11)
  sessionId INTEGER NOT NULL DEFAULT 1 REFERENCES activeSession(id) ON DELETE CASCADE,
  startedAt DATETIME NOT NULL,
  endedAt   DATETIME NOT NULL CHECK (endedAt > startedAt),
  kind      TEXT NOT NULL CHECK (kind IN ('manual', 'idle'))
);
CREATE UNIQUE INDEX activeSessionPause_start ON activeSessionPause(sessionId, startedAt);

CREATE TABLE timeEntryPause (
  id        TEXT PRIMARY KEY NOT NULL,              -- UUID string (D11)
  entryId   TEXT NOT NULL REFERENCES timeEntry(id) ON DELETE CASCADE,
  startedAt DATETIME NOT NULL,
  endedAt   DATETIME NOT NULL CHECK (endedAt > startedAt),
  kind      TEXT NOT NULL CHECK (kind IN ('manual', 'idle'))
);
CREATE UNIQUE INDEX timeEntryPause_start ON timeEntryPause(entryId, startedAt);

-- D8: the billable flag is removed (neither column has an index or constraint, so DROP COLUMN works).
ALTER TABLE timeEntry DROP COLUMN isBillable;
ALTER TABLE tag DROP COLUMN isDefaultBillable;
```

**Copying a v1 session.** v1 kept only the total active time, so the paused time is placed in one block:
- **running** (`resumedAt` set): paused total `P = (resumedAt − firstStartedAt) − accumulated`. If `P > 0`, one `manual` pause `[firstStartedAt + accumulated, resumedAt]` is added. `pausedSince` is NULL.
- **paused** (`resumedAt` NULL): `pausedSince = firstStartedAt + accumulated`, no pauses.

The active time before and after the migration is the same, which a test checks. v1 entries get no pause rows; their `activeSeconds` stays as it was, which the "≤" validation rule allows.

`activeSessionTag` is unchanged. `PauseKind`'s cases and the SQL `CHECK` lists must agree, and a test asserts that (NFR MN2). The migration runs in GRDB's migration transaction with foreign keys checked afterwards. Real data almost certainly has no active session or entries yet, because no UI can create them, but the rules are defined and tested anyway. Dropping the billable columns discards any stored flags; that is the intent of D8.

## Logging

`LogCategory.timer` is added. Start, pause, resume, commit, discard, switch and both idle operations are logged at `.notice` with durations and pause counts only. Titles, notes and tag names are never logged (NFR QA5). Failures are logged at `.error`.

## Code Style (additions)

```swift
public enum TimerRules {
    /// Active time at `now`: the span so far minus every finished pause. Never negative, because a clock set
    /// backwards is clamped to the last boundary.
    public static func activeDuration(of session: ActiveSession, at now: Date) -> Duration {
        let end = session.pausedSince ?? max(now, lastBoundary(of: session))
        let paused = session.pauses.reduce(Duration.zero) { $0 + $1.duration }
        return Duration.between(session.firstStartedAt, end) - paused
    }
}
```

- No `Date.now`. `now` comes from the service's `TimeSource` and is passed into every rule.
- `Duration.between(_:_:)` (new, in `ChronoCore/Time`) is the one place that turns two `Date`s into a `Duration`, at millisecond precision (NFR MN3). `Pause.duration` uses it.
- `TimerService` maps `PersistenceError` to `.persistence(…)` and lets nothing else through. View models never see a GRDB error.

## Testing Strategy (additions)

| Level | Location | Covers |
|---|---|---|
| Model | `ChronoCoreTests/ModelValidationTests` | Each new validation case for sessions and entries: empty, overlapping, touching (allowed), out-of-span pauses; `pausedSince` before the last pause end |
| Rules | `ChronoCoreTests/Timer/TimerRulesTests` | Every row of the operations table, including the clock set backwards, sleep gaps of hours or days, an idle start before the last boundary or in the future, a pause and resume in the same millisecond, and a lunch pause outside the span or merged with the pauses it overlaps |
| Drift | `ChronoCoreTests/Timer/TimerDriftTests` | A seeded generator (fixed seed, deterministic) builds 1,000 random sequences of start, pause, resume, removeIdle and commit, with random millisecond steps. For each sequence, the committed entry passes validation, its pauses are exactly the paused stretches in order, and `activeDuration` equals the truncated sum of the running stretches; a sequence shorter than 1 min expects `.tooShort` |
| Pause editing | `ChronoCoreTests/Timer/PauseEditingTests` | Add, update, remove and retime on sessions and entries: inside, touching, overlapping, outside the span, unknown id; the active-time formula including an entry with a deduction and a v1 entry without pauses; the 1 min floor |
| Service | `ChronoCoreTests/Timer/TimerServiceTests` | Every command against `InMemoryStores` with `FixedTimeSource`: the saved state after each command, the error cases, the switch from D2 (including the discard below 1 min), and idempotent pause and resume writing nothing |
| Migration | `ChronoDataTests/MigrationTests` | `"v2"` from a v1 fixture DB with (a) no session, (b) a running session with paused time, (c) a paused one with tags, plus entries and tags with billable values; the schema matches; the active time is the same before and after; entries, tags and entry-tag order are otherwise unchanged; `foreign_key_check` is empty |
| Contract | `ChronoDataTests/*ContractTests` | On `.grdb` and `.inMemory`: pauses round-trip for sessions and entries (order, kind, millisecond times); `update` replaces pauses (added, edited and deleted ones, ids kept); deleting an entry removes its pauses; `commit(_:thenStart:)` is atomic on success and failure, throws `.notFound` without a session, and an unknown tag leaves everything unchanged |
| Durability | `ChronoDataTests` | Save a running and a paused session with pauses to a temp-dir `DatabasePool`, close it, reopen it with a later `FixedTimeSource`: running sessions show the elapsed time added, paused ones show the same value, and the pauses are intact |

## Boundaries (differences from foundation and persistence)

- **Always:**
  - Change the active session only through `TimerService`. No other type calls `ActiveSessionStore.save`, `discard` or `commit`.
  - Pass `now` into the rules; give every rule a test before it is written (TDD).
  - Save before returning from a command, pauses included, in one transaction.
- **Ask first:**
  - Pausing automatically for any reason (idle, quit, sleep). V1 never changes a session without a user action (map interpretation 4).
  - Adding a `PauseKind` (it needs a migration and touches exports).
- **Never:**
  - Count time with ticks, `Timer`, `Task.sleep` loops, or a running total kept in memory or in the database.
  - Commit or discard a session as a side effect of anything but a user command (D2's switch is a user command).

## Success Criteria

1. Migration `"v2"` turns the three v1 fixtures into the v2 schema above. A running v1 session with paused time gets one `manual` pause `[firstStartedAt + accumulated, resumedAt]`, a paused one gets `pausedSince = firstStartedAt + accumulated`, and the active time is unchanged in both. `foreign_key_check` is empty. No table has a billable column, and every entry and tag keeps all its other values.
2. Pauses are stored: start 10:00, pause 10:30, resume 10:45, pause 11:00, resume 11:20, commit 12:00. The entry spans 10:00–12:00, has two `manual` pauses (10:30–10:45, 11:00–11:20) and `activeDuration` 1h 25m. It reads back identically from both stores.
3. Precision: 1,000 pause and resume cycles, each running 1.4 s and paused 0.3 s, then commit. The entry stores 1,000 pauses and `activeDuration` = 1,400 s (not 1,000 s). The seeded drift suite passes with 1,000 sequences.
4. Sleep and reboot: a session running since `t`, with the store reopened at `t + 9h 30m`, shows `activeDuration` = 9h 30m − its pauses. A paused session reopened at the same time shows the same value it was paused at.
5. Clock set backwards: with the clock moved 1 h behind the last boundary, `activeDuration` doesn't drop, and a pause taken then starts at the last boundary. A commit (of ≥ 1 min) then produces an entry that passes `TimeEntry.validated()`.
6. D1: running 10:00–12:00, paused at 12:00, committed at 14:00 → `startedAt` 10:00, `endedAt` 12:00, `activeDuration` 2 h, no pauses (the open pause after 12:00 isn't part of the entry).
7. D2: with a session running 45 min, `start(draft)` leaves one new committed entry of 45 min and a new running session. If the save of the new session fails (unknown tag), neither the entry nor the change exists and the old session is still there. With a current session under 1 min, it is discarded and no entry is written.
8. `commit` at 59 s of active time throws `.tooShort(minimum: 1 min)` and leaves the session unchanged; at 60 s it commits. `commit(lunch:)` with a 45 min pause in a 6 h session stores 5h 15m and the pause; a lunch pause over a 10 min pause becomes one 45 min pause and still stores 5h 15m. A lunch pause outside the span throws `.invalidPause(.pauseOutsideSpan)`; one that leaves less than 1 min throws `.tooShort`.
9. Idle: running since 09:00, idle from 11:00, back at 11:30.
   - `removeIdle(from: 11:00)` adds an `idle` pause 11:00–11:30, gives 2 h active at 11:30 and keeps counting.
   - `splitAtIdle(from: 11:00)` commits 09:00–11:00 (2 h) and starts a new, empty session (no title, tags or notes) at 11:30. With idle from 09:00:30 instead, nothing is committed and the empty session starts.
   - Either operation on a paused session throws `.notRunning`.
10. Resuming a past entry copies its title and tags, but not its notes or pauses, and starts at `now`. With a session already active it switches as in criterion 7.
11. `TimeEntry`, `Tag` and `ActiveSession` have no billable property, and `grep -rni billable Packages/ChronoKit/Sources --exclude-dir=Migrations` finds nothing. (The migrations must keep the word: v1 created the columns and can't be edited, and v2 drops them.)
12. Editing pauses by hand (D11) through `applying`, on the criterion-2 entry (10:00–12:00, pauses 10:30–10:45 and 11:00–11:20, 1h 25m):
    - adding 11:40–11:50 gives three pauses and 1h 15m; adding 10:40–10:50 (overlaps) throws `.invalidPause(.pausesOverlap)`; adding 11:50–12:10 (past the end) throws `.invalidPause(.pauseOutsideSpan)`;
    - moving the first pause to 10:30–11:00 gives 1h 10m; deleting the second gives 1h 45m;
    - retiming the entry to 10:35–12:00 clips the first pause to 10:35–10:45 and gives 55 min (span 1h 25m − pauses 30 min);
    - an edit that would leave under 1 min throws `.tooShort`;
    - changes that cross in between (two pauses moved past each other) are accepted when the final list is valid;
    - on a running session, pauses added, moved and deleted through `apply` are saved at once and the clock follows. A pause ending after `now` is refused.
13. `DurationFormat.clock` formats 0 s as `00:00:00`, 6,141.9 s as `01:42:21` and 90,187 s as `25:03:07`.
14. Performance (Debug, this Mac):
    - each command finishes in under 50 ms on the GRDB store, including a session with 1,000 pauses;
    - the persistence budget still holds with pauses: a one-year `entries(overlapping:)` call over 10,000 entries with 3 pauses each returns in under 150 ms.
    
    Both are measured once and recorded in `CONSTRAINTS.md`.
15. `make check-task` is green. `ChronoCore` and `ChronoData` coverage stay ≥ 95%. No new finding from B1–B20 or the floor, and `SPEC-persistence.md` is updated to the v2 models and schema.

## Out of Scope (Deferred)

- **Undo of commit or discard:** a UI concern for `tracker` (persistence deferred item).
- **Editing the open pause's start.** (The session's own start is D12.) A stable session id instead of `firstStartedAt` as the name.
- **Warning about long-running timers** (for example over 12 h): the idle prompt covers the common case. Revisit after M1 if forgotten timers still happen.
- **Pausing automatically on idle, sleep or quit:** not in V1 (D3, map interpretation 4).
- **A `break` pause kind** for micro-break rhythms: `schedule` decides whether it needs one. Adding it is Ask first.
- **Splitting entries at midnight:** an entry that crosses midnight stays one entry, pauses included. Splitting per day belongs to `timeline` and `analytics`.

## Open Questions

None. Settled: the follow-on session after a split is empty (D7), the billable flag is removed (D8), the minimum entry length is 1 min (D9), pauses are stored (D10), and they can be added, edited and deleted by hand (D11).
