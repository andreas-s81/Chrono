# Tasks: data-portability

Each task: tests first where there is logic, `make check-fast` green after edits, unit tests green when done.
"SC n" = spec success criterion n. **Commits wait for the UI tests** (screen locked); snapshot after the module.

- [x] T1 Protocol, snapshot names, `FileBackupStore.create`/`verify`/`snapshots()`; single-file proof on a WAL source (SC 2, 5)
- [x] T2 `stageRestore`, cancel, `PendingRestore.apply` (good, bad, none, failing move) (SC 6)
- [x] Checkpoint A: `ChronoData` 98.6%; advisor
- [x] T3 `BackupPolicy`, `BackupSchedule`, `RetentionRules` (newest verified never pruned), delete/prune (SC 1, 3, 4)
- [x] T4 `ExportOptions`, ranges, JSON/CSV/Markdown encoders, SQLite copy bytes (SC 7)
- [x] T5 `PortabilityViewModel`, `BackupScheduler`, fake store (SC 1–6)
- [x] Checkpoint B: view-model files 96.6%
- [x] T6 Screen, cards, file panels, restore alert, previews, rendering (SC 2, 5–7)
- [x] T7 Wiring: folder, pending restore at launch, scheduler, quit hook, sudden-termination check, in-memory probe (SC 3, 6)
- [x] T8 (UI flow compiled, not run: screen locked) Performance tests and the UI flow (SC 8)
- [x] Checkpoint C: advisor (found the quit hook hang; fixed, re-probed)
- [x] T9 Close-out: docs, numbers, decision log, snapshot, archive (SC 9)
