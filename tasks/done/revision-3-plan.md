# Implementation Plan: revision 3, full-codebase review fixes

Source: the full-codebase review of 2026-12-06 at `0d76cfc` (five reviewers: Core, Data/System/App, Features ×2,
tests and tooling). Every finding, Required to Nit, is a task in `tasks/todo.md`. Specs inherit
`spec/SPEC-foundation.md`; spec edits land before the code that follows them.

## Overview

No new dependency, no entitlement change, no module boundary change, no export-format change (the Markdown
duration fix makes the output match D10's `6h 30m` as specced).

## Architecture Decisions

- **Restore validation (data-portability D6/D5).** `verify` gains a full check: the migration table is a known
  prefix, the candidate migrates in a scratch in-memory copy, every row decodes through the record types, and the
  schema holds no object a fresh migration doesn't create (triggers, views, extra tables). `Startup` rolls a restore
  back when the database fails to open right after it was applied. Launch removes `.partial` snapshot files and a
  stale restore candidate.
- **Millisecond time (timer-core).** Stored dates have millisecond precision (GRDB's text format). Timer commands
  round `now` to the millisecond, and the in-memory fakes store dates the same way, so a returned session equals
  the stored one. A contract test round-trips sub-millisecond dates on both stores.
- **Pause batches (timer-core).** The editor's Save builds the final pause list and validates it once.
- **Duplicate ids (persistence).** Inserting an id that exists throws `PersistenceError.duplicateID` on GRDB and the
  fakes alike.
- **Quit snapshot without a semaphore.** `applicationShouldTerminate` returns `.terminateLater` and replies from a
  Task, with the same 5 s cap.
- **Tests stay as strong.** The timer performance test takes the best of several samples against the same budget;
  waits use signals, not longer timeouts.
- **Tooling.** `check-boundaries.sh` gains the missing patterns; `floor_guard.py` covers the bypasses the review
  found. `make install-hooks` installs an optional pre-commit hook running `make floor` (not installed by default).

## Order

T1 test reliability → T2 restore and data → T3 core → T4 features → T5 nits → T6 mutation-survivor tests and
ChronoSystem extractions → T7 tooling → T8 CONSTRAINTS numbers, `make check-task`.
