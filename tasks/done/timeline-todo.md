# Tasks: timeline

Each task: tests first where there is logic, `make check-fast` green after edits, unit tests green when done.
"SC n" = spec success criterion n. **Commits wait for the UI tests** (screen locked); snapshot after the module.

- [x] T1 `TimelineSpan`: days shown, previous/next, month ends, locale week start (SC 1)
- [x] T2 `TimelineLayout`: midnight cut, pause gaps, lanes for chains and nests, touching is not overlap (SC 2, 3)
- [x] T3 `WeekSummary` and `MonthSummary`: totals by start day, per tag, same-moment comparison, average, day off (SC 7, 9)
- [x] T4 `EntryPlacement`: drag snap/minimum/future, duplicate, preset on today, past, empty and future days (SC 4, 5, 8)
- [x] Checkpoint A: `ChronoCore` ≥ 95%
- [x] T5 View model: follow entries, session, tags, targets; navigate; select; filter; zoom (SC 1, 6, 7)
- [x] T6 View model actions: editors with prefill, duplicate, presets, delete, override steps and Reset; app commands blocked while the sheet is open (SC 4, 5, 7, 8, 11)
- [x] Checkpoint B: view-model files ≥ 90%
- [x] T7 Canvas: grid, columns, blocks, gaps, overlap marks, LIVE, now line, weekend column, drag to create; block style with contrast test (SC 2–5)
- [x] T8 Header, legend, metrics, breakdown, presets, inspector, month grid, ⌥−/⌥+ with real-event test (SC 1, 3, 5–9, 11)
- [x] T9 Wiring, previews, rendering in both themes, performance test, UI flow, smoke run (SC 10)
- [x] T10 Close-out: docs, numbers, decision log, snapshot, archive (SC 12)

Done 2026-12-06. Not run: `TimelineFlowTests` (screen locked); see "Unverified" in `spec/SPEC-timeline.md`.
