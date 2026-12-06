# Plan: data-portability

Source spec: SPEC-data-portability.md

Status: planned 2026-12-06, written autonomously (no approval gate: the goal says to continue without you).

## Order and why

Risk first: the data layer decides whether a snapshot is one clean file and whether a restore can lose data, so it is built and proven on temporary folders before any rule, view model or screen exists. Then the pure rules and encoders, then the view model and scheduler, the screen, wiring and the flow.

Dependencies: `ChronoData` (`AppDatabase`, GRDB) ← `FileBackupStore`, `PendingRestore`; `ChronoCore/Portability` holds the pure rules and the `BackupStore` protocol (so the data layer's task writes the protocol first, small); `ChronoFeatures` uses only the protocol. Nothing needs a new package or entitlement.

## Tasks

- **T1 Protocol, names and the single-file snapshot (riskiest).** `ChronoCore/Portability`: `SnapshotKind`, `Snapshot`, `SnapshotName` (make/parse; foreign names rejected), `BackupStore` protocol. `ChronoData`: `FileBackupStore.create` (online backup into a temp name, rollback-journal mode, verify read-only, rename in place), `verify`, `snapshots()` listing only exact names. Tests on temp dirs with a WAL pool as the source: one file, no sidecars after verifying, equals the source, corrupt/non-database/newer refused, older accepted, consistent under a concurrent write.
- **T2 Restore staging and `PendingRestore.apply`.** `stageRestore` (verify → safety snapshot → copy to the pending path; cancel removes), `PendingRestore.apply(at:)` (good file replaces and the old database and sidecars move to `Replaced/`; bad file moves to `Replaced/pending-…-failed`; none does nothing; every failure leaves the current database untouched). Tests on temp dirs, including a failing move midway.
- **Checkpoint A (advisor):** T1 and T2 only. `ChronoData` coverage ≥ 95%.
- **T3 Core rules.** `BackupFrequency`, `BackupPolicy` (Codable, defaults, tolerant decoding), `BackupSchedule` (due and next for each frequency across midnight, DST, a missed day; measured from the newest automatic snapshot), `RetentionRules` (count, age, "all", manual and restore exempt, newest verified never pruned). Delete/prune in `FileBackupStore`.
- **T4 Export.** `ExportOptions`, `ExportRange` (all, last 30 days, this quarter, custom; start-in rule), `ExportEncoder` JSON/CSV/Markdown per D8–D10. `BackupStore.databaseCopy()` for the SQLite export. Tests as in the spec.
- **T5 View model and scheduler.** `PortabilityViewModel` (policy load/save, history, run now, restore flow, export), `BackupScheduler` (launch check, sleep to next due, restart on policy change and day change, cancel), in-memory `BackupStore` fake. Tests with a manual clock and a recording sleeper. Checkpoint B: view-model files ≥ 90%.
- **T6 Screen.** Tokens none; `PortabilityScreen` with the three cards, `.fileExporter` for exports and "Save a Copy…", `.fileImporter` for restore with security-scoped access, the restore alert, failure message, previews in both themes, rendering tests (empty, with history, alert, failure), catalog strings.
- **T7 Wiring.** `App/PortabilityWiring.swift`: backup folder (container `Backups`, or a temporary folder for an in-memory launch), `Startup` applies `PendingRestore` before opening the database (skipped in memory), `AppDelegate` starts the scheduler and handles quit (`.terminateLater`), `ShellWiring` screen. Check `NSSupportsSuddenTermination` is absent. Smoke probe in memory only.
- **T8 Performance and UI flow.** `PerformanceTests`: snapshot of 10,000 entries and the JSON export within 1 s each. `AppUITests/PortabilityFlowTests`: ⌘E, Run Backup Now, a history row, choose an export format, audit.
- **T9 Close-out.** Docs, CONSTRAINTS numbers, decision log (D1 with the two thread links, D6, D7, D8 listed), "Left for you to check", snapshot `refs/snapshots/data-portability`, archive plan and todo, record the order in decisions D10.

## Checkpoints

A after T2, B after T5, C after T8 (advisor each).

## Risks

- WAL sidecars leaking into snapshots (T1 proves it, falls back to `journal_mode=DELETE`).
- Restore losing data (T2; alert-then-snapshot order in the view model, T5).
- Pruning everything (T3 test).
- Quit hook skipped by sudden termination (T7 check).
- No probe touches the real `Application Support/Chrono`; all file tests use temporary folders and the app runs only with `-ChronoInMemoryStore YES`.
