# Tasks: revision 3, review fixes

Paths are relative to `Packages/ChronoKit/Sources/` unless they start with `App/`, `Tests/`, `scripts/`, `spec/`.

## T1 Test reliability
- [x] R3a `Tests/ChronoDataTests/TimerPerformanceTests.swift:58`: best of several samples, same 50 ms budget
- [x] R3b `Tests/ChronoFeaturesTests/Timeline/TimelineViewModelTests.swift:49`: wait on a signal
- [x] R3c full `make test-unit` green 5× in a row (2026-12-06)

## T2 Restore and data
- [x] R1 `ChronoData/FileBackupStore.swift` verify: migration prefix, scratch migrate, decode rows (spec D5/D6)
- [x] R1b `App/Startup.swift`: roll back a restore whose database then fails to open
- [x] O-trig reject schema objects a fresh migration lacks; `trusted_schema=OFF` for candidates
- [x] O-partial launch cleanup of `.partial` snapshots and stale restore candidate
- [x] R2 test the rollback loop in `PendingRestore.swift:47-51`
- [x] N `PendingRestore` stamp from the pending file, not `now`
- [x] N `prepareRestore(.snapshot)` checks `SnapshotName.parse`
- [x] N `-ChronoInMemoryStore` only in Debug
- [x] N `AppDatabase.swift:98,101` log path without the home folder
- [x] N holiday name length counted in code points (`NagerResponse`, `HolidayStoreRules`)
- [x] N `CarbonHotKeyRegistrar` checks the hot-key id
- [x] R11b `App/AppDelegate.swift:41` `DispatchSemaphore` kept under exception E2 (`.terminateLater` never gets the
      main actor); B5 now matches semaphores

## T3 Core
- [x] R4 millisecond dates: `TimerService` rounds `now`; fakes round; round-trip contract test
- [x] R5 pause batch validated once (`TimerService+Pauses.swift:66-75`, `EntryEditorViewModel.swift:198-212`)
- [x] O split/removeIdle take `expecting:` (`ScheduleAutomation+Prompt.swift:25-31`)
- [x] O duplicate id → `PersistenceError.duplicateID` on both stores + contract tests
- [x] N time-unit literals, one home for minutes-per-hour/day
- [x] N `TimerRules.swift:59` doc comment
- [x] N `CapacitySummary.swift:42` week-number comment
- [x] N `InMemoryBackupStore` whole-second dates; Markdown durations pinned to the export locale

## T4 Features
- [x] R6 timeline refetches on day change (`TimelineViewModel`, split file first)
- [x] R7 export / save-copy failures surfaced (`ExportCard.swift:54`, `HistoryCard.swift:47`)
- [x] R8 scheduler failure dismissable (`PortabilityViewModel.swift:77,152`)
- [x] R9 analytics clears figures on failure (`AnalyticsViewModel.swift:165`)
- [x] O long-lived observers retry and report (`TimerControlsViewModel.run`, `StatusLabelViewModel.run`, `BackupScheduler`)
- [x] O in-flight guards: quick presets, editor Save, restore buttons
- [x] O portability policy load error surfaced, failed change rolled back
- [x] O user-facing error text via one describer
- [x] O export encoding off the main actor
- [x] O tags sidebar without all-time totals
- [x] O shared card parts to ChronoDesign; one file-document type
- [x] O `panelClosed()` out of `MenuBarPanel.swift`; header-click logic into the timeline view model
- [x] O editor delete requested from `onDismiss`; ⌥T via key monitor (tracker D6); TagsTable row height
- [x] O analytics/focus follow generation token
- [x] O ExportCard range in the view model
- [x] N ticks gated, composed strings, size limits, error labels, log categories, HeroCard time zone, 0.45 token,
      BackupCard day maths, hours conversion, retry delay constant, holidays locale,
      target override rollback, TimelineSideColumn clamp, QuickPreset lengths in `TimelineLimits`
- [x] N `TagEditorViewModel` no longer imports ChronoDesign: `App/` injects `TagPalette.presets` (foundation
      resolved decision 9, approved 2026-12-06); `TagsScreenViewModel` takes a `Context` (CC2)

## T5 Tests for survived mutants and ChronoSystem logic
- [x] `TimerService.swift:117`, `FileBackupStore.swift:186`, `IdleTracker.swift:21` (both `> 0` and `>=`),
      `ReminderPlanner.swift:35`, `RetentionRules.swift:18`: each mutant re-applied, killed, restored
- [x] `ScheduleAutomation.swift:97` `tracker.reset()`: equivalent mutant (a pause resets in `react()`; a swap is
      re-derived from the last input on the next poll); `pauseForgetsIdle` kept as a behaviour test
- [x] hot-key modifier mapping, authorization mapping, panel resign rule extracted and tested
- [x] fixed sleeps replaced where a signal exists (the rest are "nothing happens" checks); backup store contract suite

## T6 Tooling
- [x] `check-boundaries.sh`: B3 `= .now`/`timeIntervalSinceNow`, `Calendar.current`, `Color(.sRGB`, `DispatchSemaphore`,
      `static let instance`, `try?` comment in a string, `init` length
- [x] `floor_guard.py`: `allCases` narrowing, `#if false`, `|| true`, guard scripts' removed lines, `test-unit` recipe
- [x] `make install-hooks` (optional pre-commit `make floor`, not installed)

## T7 Wrap-up
- [x] CONSTRAINTS rows for new rules, numbers table, rendering tests noted as smoke tests
- [x] check-task's parts green on 2026-12-06: lint, test-unit (5×), coverage, test-ui (193 s), release. The floor
      reports only E2 and the `check-boundaries.sh` edits, which need their own commit before `make check-full`
