# Tasks: command-palette

Each task: tests first where there is logic, `make check-fast` green after edits, unit tests green when done.
"SC n" = spec success criterion n. **Commits wait for the UI tests** (screen locked); snapshot after the module.

- [x] T1 `SearchTerms` in `ChronoCore/Search` (SC 2)
- [x] T2 Tags: `focus` reveals an archived tag (SC 3)
- [x] T3 `CommandPaletteViewModel`, items, actions, run-after-dismiss, `canPresent` (SC 1–4, 6)
- [x] Checkpoint A: advisor
- [x] T4 `ShellSheet` slot, `RootView` presents it (SC 1)
- [x] T5 Sheet, rows, arrow-key monitor, strings, identifiers, previews, rendering (SC 2, 6)
- [x] T6 `App/PaletteWiring`, action registered, in-memory probe (SC 1, 3, 4)
- [x] T7 (UI flow compiled, not run: screen locked) Performance tests and the UI flow (SC 5, 7)
- [x] Checkpoint B: advisor (found the canPresent key-window bug; fixed, probed)
- [x] T8 Close-out: docs, numbers, decision log, snapshot, archive (SC 6)
