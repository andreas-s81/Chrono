# Tasks: analytics

Each task: tests first where there is logic, `make check-fast` green after edits, unit tests green when done.
"SC n" = spec success criterion n. **Commits wait for the UI tests** (screen locked); snapshot after the module.

- [x] T1 `AnalyticsRange` and `AnalyticsPeriod`: days of a range, previous period (whole days and the last day's cut), YTD and leap days, the entry window and the streak lookback (SC 1)
- [x] T2 `AnalyticsReport.Aggregates` from finished entries and the read pass for total and change, average and goal, consistency, target compliance; days before the first entry and today per D0, D4, D6 (SC 1, 2)
- [x] T3 Read-pass shapes: peak window, categories by first tag with rounding to 100, heatmap weeks, streak; `report(session:at:)` with a **property test**: aggregates read with a session equal a from-scratch report that treats the session as an entry ending then, at several moments (SC 2, 4, 5, 7)
- [x] Checkpoint A: `ChronoCore` ≥ 95%; advisor
- [x] T4 `ReportEncoding`: CSV (RFC 4180) and JSON (`chrono-report`, version 1) (SC 6)
- [x] T5 View model: range, follow from `.task` (entries, previous totals and last day, session, tags, targets), day change restarts it, hover, failure (SC 1, 3, 6, 7)
- [x] Checkpoint B: view-model files ≥ 90%
- [x] T6 Design tokens for heatmap steps with contrast test; figure cards and header (range picker, export menu) (SC 1, 2)
- [x] T7 Trend chart, donut and category rows, heatmap with streak pill and labels, VoiceOver labels, empty states (SC 2–5)
- [x] T8 `ReportLayout`, PNG and PDF rendering, `.fileExporter` documents, pasteboard closure; Save as Image buttons; exports call the screen's read pass at `time.now` and a test shows their totals equal the figures shown at the same moment (SC 6)
- [x] T9 Wiring, previews, rendering in both themes and each range, performance test, UI flow, smoke probe (SC 8)
- [x] T10 Close-out: docs, numbers, decision log, snapshot, archive (SC 9)
