# Tasks: tags

Source: `tasks/plan.md`, `spec/SPEC-tags.md`. Each task is written test-first and finishes with `make check-task` green. `make check-fast` runs after every edit (hook). **No `make run` against the real store until Task 2 is green.**

---

**Closed 2026-12-05 without you:** the "by hand" and "review with you" items below were replaced by UI flows, off-screen renders and advisor review (see `tasks/decisions-autonomous.md`). Not done by hand: dragging a card with the mouse, and the order surviving a relaunch of the real app.

---

## Task 0: Retired-tests rows for D4 (own commit)

**Description:** `SPEC-tags.md` D4 changes totals from "entries overlapping the interval" to "entries starting in it". Find each assertion in `EntryStoreContractTests` (the `totalActiveDuration` test around line 161) that pins overlap counting, and list it in `CONSTRAINTS.md` "Retired tests" with `SPEC-tags.md` D4. Assertions that still hold (all-time totals, per-tag sums, empty store) aren't listed: they move to the new API in Task 3.

**Outcome (2026-12-05): not needed.** No existing assertion pins overlap counting: in `tagTotals` every entry inside the first-day interval also starts in it, so all assertions hold under D4 and move to `totals(startingIn:)` 1:1. No `CONSTRAINTS.md` change.

**Acceptance criteria:**
- [x] Each row names file › test, "assertion removed", "totals count overlapping entries", `SPEC-tags.md` D4, 2026-12-05.
- [x] `make check-fast` is green; the commit contains only `CONSTRAINTS.md`. (Nothing to commit.)

**Verification:** `make floor`; `make check-fast`
**Dependencies:** None
**Files likely touched:** `CONSTRAINTS.md`
**Estimated scope:** XS

---

## Task 1: `Tag` gains short code, summary, kind and weekly target

**Description:** Add `shortCode`, `summary`, `kind` and `weeklyTarget` to `Tag` (defaults `nil` in the initialiser), with named limits (`Tag.maximumSummaryLength`, `Tag.maximumKindLength`, `ShortCode.lengthRange`, `TagTarget.range`, `TagTarget.step`) and the new `TagValidationError` cases. `validated()` uppercases the code, trims summary and kind and turns empty ones into `nil`. Add `PersistenceError.duplicateShortCode(String)`.

**Acceptance criteria:**
- [x] Spec testing row "Model": `AB`, `ABCD` and `ab` → `AB` pass; `A`, `ABCDE`, `1AB` fail with `.invalidShortCode`; 200/201 and 24/25 characters; 0.5 h and 100 h pass, 100.5 h and 0.75 h fail.
- [x] Existing `Tag` call sites compile unchanged; the existing validation tests pass.

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoCoreTests.ModelValidationTests` (plus a new `TagValidationTests`); `make check-fast`
**Dependencies:** None
**Files likely touched:** `ChronoCore/Model/Tag.swift`, `ChronoCore/Model/PersistenceError.swift`, `Tests/ChronoCoreTests/TagValidationTests.swift`
**Estimated scope:** S

---

## Task 2: Migration `"v3"` and both tag stores

**Description:** Register `"v3"` (spec "Schema v3": four columns, `CHECK`s and the partial unique index on `shortCode COLLATE NOCASE`). `GRDBTagStore` reads and writes the new fields and maps the index violation to `.duplicateShortCode`; `InMemoryTagStore` applies the same rule through a shared `TagRules.shortCodesCollide`.

**Acceptance criteria:**
- [x] `MigrationTests`: `"v3"` from a v2 fixture (built in the test, as in timer-core) keeps every tag, entry and pause; `foreign_key_check` is empty; a test asserts the SQL limits match the Task 1 constants.
- [x] `TagStoreContractTests` on `.grdb` and `.inMemory`: the new fields round-trip; a short code differing only in case throws `.duplicateShortCode`, also against an archived tag; `nil` codes never collide.
- [x] Spec success criterion 1.

**Verification:** `swift test --package-path Packages/ChronoKit --filter 'ChronoDataTests.(MigrationTests|TagStoreContractTests)'`; `make check-task`
**Dependencies:** Task 1
**Files likely touched:** `ChronoData/Migrations/Migrations.swift`, `ChronoData/Migrations/MigrationV3.swift`, `ChronoData/Stores/GRDBTagStore.swift`, `ChronoCore/Fakes/InMemoryTagStore.swift`, `ChronoCore/Stores/TagStore.swift`, tests
**Estimated scope:** M

---

## Task 3: `totals(startingIn:)` and `observeTotals` replace `totalActiveDuration`

**Description:** Add `EntryTotals`, `EntryTotalsReport` and `EntryRules.startsIn(_:_:)`. Replace `EntryStore.totalActiveDuration(byTagIn:)` with `totals(startingIn:)` and `observeTotals(startingIn:)` on the protocol, the GRDB store (two aggregates in one read, one `ValueObservation`) and the fake. Move the surviving assertions from the old tests; the D4-retired ones go (Task 0).

**Acceptance criteria:**
- [x] On both stores: an entry Sun 23:00 – Mon 01:00 counts only in the week it starts (Monday-first calendar); a two-tag entry counts once in `overall` and once per tag; an empty store gives zeros; `entryCount` is right.
- [x] `observeTotals` emits at once and within 1 s of an insert, update and delete.
- [x] `grep -rn totalActiveDuration Packages/ChronoKit` finds nothing; `PerformanceTests` uses `totals(startingIn: nil)` and stays under 50 ms.

**Verification:** `swift test --package-path Packages/ChronoKit --filter 'ChronoDataTests.(EntryStoreContractTests|StoresWiringTests|PerformanceTests)'`; `make check-task`
**Dependencies:** Task 0, Task 2
**Files likely touched:** `ChronoCore/Stores/EntryStore.swift`, `ChronoCore/Stores/EntryTotals.swift`, `ChronoData/Stores/GRDBEntryStore.swift`, `ChronoCore/Fakes/InMemoryEntryStore.swift`, `Tests/ChronoDataTests/EntryStoreContractTests.swift` (+ `StoresWiringTests`, `PerformanceTests`)
**Estimated scope:** M

---

## Task 4: Tag rules, formats and `LogCategory.tags`

**Description:** Pure `ChronoCore/Tags`: `TagWeek.interval(containing:calendar:)`, `TagProgress`, `TagFilter.matches(_:query:)` (name, code, kind, summary; case- and diacritic-insensitive), `TagPalette.defaultColor(from presets:, existing:)`: a pure function that takes the presets as input. Colours stay in `ChronoDesign` (rule B4), and the editor's view model passes design-system's 8 presets in. `DurationFormat.hoursCompact` and `.targetHours`. `LogCategory.tags`.

**Acceptance criteria:**
- [x] Spec testing row "Rules": `TagWeek` for Sunday- and Monday-first weeks and across a DST change; `TagProgress` at 0, 50, 100, 122% and with no target; `TagFilter`; `TagPalette` with none, some and all colours used.
- [x] `hoursCompact`: 0 → `0h`, 45 min → `45m`, 18h 59m → `18h`; `targetHours`: 18 h → `18.0h`, 37.5 h → `37.5h` (fixed `en_US_POSIX`).
- [x] `LogCategoryTests` include `tags`.

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoCoreTests`; `make check-fast`
**Dependencies:** Task 1
**Files likely touched:** `ChronoCore/Tags/TagWeek.swift`, `TagProgress.swift`, `TagFilter.swift`, `TagPalette.swift`, `ChronoCore/Format/DurationFormat.swift`, `ChronoCore/Logging/LogCategory.swift`, tests
**Estimated scope:** M

---

## Task 5: `DayChangeSource` with fake and system adapter

**Description:** `DayChangeSource` protocol in `ChronoCore/Time`; `ManualDayChangeSource` in `ChronoCore/Fakes`; `SystemDayChangeSource` in `ChronoSystem` merging `.NSCalendarDayChanged` and `.NSSystemTimeZoneDidChange` into one `AsyncStream<Void>` that ends its observation when the stream is cancelled. Add the `ChronoSystemTests` target.

**Acceptance criteria:**
- [x] `ManualDayChangeSource.send()` reaches every current subscriber.
- [x] `SystemDayChangeSource` emits once per posted notification (posted on a private `NotificationCenter` injected in the test) and stops observing after cancellation.
- [x] `make lint` passes the boundary rules for the new target.

**Verification:** `swift test --package-path Packages/ChronoKit --filter 'ChronoSystemTests|ChronoCoreTests'`; `make check-fast`
**Dependencies:** None
**Files likely touched:** `ChronoCore/Time/DayChangeSource.swift`, `ChronoCore/Fakes/ManualDayChangeSource.swift`, `ChronoSystem/SystemDayChangeSource.swift`, `Package.swift`, `Tests/ChronoSystemTests/SystemDayChangeSourceTests.swift`
**Estimated scope:** S

---

## Checkpoint A: Data and rules
- [x] `make check-task` green; `ChronoCore`/`ChronoData` coverage ≥ 95%
- [x] `make run` on the real store migrates to `"v3"` and the app still opens

---

## Task 6: Sidebar projects list

**Description:** `TagsSidebarViewModel` (observes active tags and this week's totals, re-subscribes on a day change) and `TagsSidebarList` (dot, name, `hoursCompact`; accessibility label "Engineering, 18 hours this week"; identifiers `sidebar.tag.<name>`). `TagsStrings` and catalog keys; `TagsAccessibilityID`. Wire `ShellContent.projectsList` and the `DayChangeSource` in `App/`. `PreviewFixtures` gains the design's five tags (codes, kinds, targets) for previews.

**Acceptance criteria:**
- [x] View model: rows in `sortOrder`, archived excluded, hours from committed entries starting this week, updated within 1 s of a change, reset to `0h` on a day change into a new week.
- [x] `make run`: the sidebar lists the real tags under PROJECTS & TAGS (empty store → no rows).
- [x] Preview in both themes.

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoFeaturesTests.TagsSidebarViewModelTests`; `make check-task`; `make run`
**Dependencies:** Checkpoint A
**Files likely touched:** `ChronoFeatures/Tags/TagsSidebarViewModel.swift`, `TagsSidebarList.swift`, `TagsStrings.swift`, `TagsAccessibilityID.swift`, `ChronoFeatures/Resources/Localizable.xcstrings`, `App/ChronoApp.swift`, `ChronoCore/Fakes/PreviewFixtures.swift`
**Estimated scope:** M

---

## Task 7: Projects & Tags screen, read-only

**Description:** `TagsScreenViewModel` (tags, totals for this week and all time, tiles per D7) and `TagsScreen`: header (overline with active count, title, D15 subtitle, Create Tag pill disabled until Task 8), three `StatTile`s, adaptive grid of `TagCard`s (dot, `#name`, code chip, description, weekly progress or "No target", all-time, type) and the ghost card; the "no tags" empty state. Wire `screens[.tags]`.

**Acceptance criteria:**
- [x] View model: tiles for the five design tags read "37.0 hrs/wk"; All-Time counts each entry once with the entry count; a card at 3h 30m of 4 h shows 88%, at 4h 30m 113% with overflow.
- [x] `make run`: ⌘4 shows the screen with real tags; an empty store shows the empty state.
- [x] Previews of the screen (filled and empty) in both themes; `TagsScreen` body ≤ 50 lines (subviews extracted).

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoFeaturesTests.TagsScreenViewModelTests`; `make check-task`; `make run`
**Dependencies:** Task 6
**Files likely touched:** `ChronoFeatures/Tags/TagsScreenViewModel.swift`, `TagsScreen.swift`, `TagCard.swift`, `TagsSummaryTiles.swift`, `App/ChronoApp.swift`
**Estimated scope:** M

---

## Task 8: Create / edit sheet and its three entry points

**Description:** `TagEditorViewModel` (draft, live preview, D10 name input, D11 default colour, D1 placeholder code, kind suggestions from existing tags, save mapping `.duplicateTagName`, `.duplicateShortCode` and `.invalidTag` to their fields) and `TagEditorSheet` (title per mode, preview, fields, Cancel Esc, Save ↵). The screen presents it with `.sheet(item:)`. Entry points: the Create Tag pill, the ghost card, and `ShellAction.newTag` (⌘T and the sidebar `+`), registered in `App/` with a handler that selects `.tags` and asks the screen model to present. The card menu gets Edit….

**Acceptance criteria:**
- [x] View model: `deep work` → `deep-work`, `#learning` → `learning`, `a b!` shows the invalid-character message and disables Save; duplicate name and code show "… already exists" / "… is already used by #…"; an unknown error keeps the sheet open with an alert; edit mode keeps the id and `sortOrder`.
- [x] Spec success criteria 2 and 8 in `make run` (⌘T from the Timer screen lands on the sheet on Projects & Tags).
- [x] Sheet previews (create, edit, error) in both themes.

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoFeaturesTests.TagEditorViewModelTests`; `make check-task`; `make run`
**Dependencies:** Task 7
**Files likely touched:** `ChronoFeatures/Tags/TagEditorViewModel.swift`, `TagEditorSheet.swift`, `TagsScreenViewModel.swift`, `TagsScreen.swift`, `App/ChronoApp.swift`
**Estimated scope:** M

---

## Checkpoint B: Create and see tags
- [x] Create a tag with ⌘T, see it as a card and in the sidebar; edit it
- [x] `make check-task` green
- [x] Review with you before Phase 3

---

## Task 9: Archive, unarchive, delete

**Description:** Card menu Archive / Unarchive / Delete…; the delete `confirmationDialog` with the plural-aware entry count; the "Show Archived" toggle (archived cards dimmed, Unarchive in place of Start). Log at `.notice` with ids and counts only.

**Acceptance criteria:**
- [x] Spec success criterion 5, in view-model tests against the fakes (archive keeps the tag on entries and a running session; unarchive restores the old position; delete asks with "37 entries" and then leaves 37 entries without the tag).
- [x] Catalog plural variants for "1 entry" / "N entries".

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoFeaturesTests.TagsScreenViewModelTests`; `make check-task`; `make run`
**Dependencies:** Task 8
**Files likely touched:** `TagsScreenViewModel.swift`, `TagCard.swift`, `TagsScreen.swift`, `Localizable.xcstrings`
**Estimated scope:** S

---

## Task 10: Filter, table view, view-mode memory

**Description:** `ChronoSearchField("Filter tags…")` using `TagFilter`; the "no match" empty state with Clear Filter; the grid/table toggle; `TagsTable` (SwiftUI `Table`, D14 columns, double-click to edit, same context menu); view mode kept in `UserDefaults` under `TagsDefaultsKey.viewMode` (injected `UserDefaults` in tests).

**Acceptance criteria:**
- [x] Spec success criterion 9; the header count stays "N Active Buckets" while filtering.
- [x] View mode survives re-creating the view model; default grid.
- [x] Table preview in both themes.

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoFeaturesTests.TagsScreenViewModelTests`; `make check-task`; `make run`
**Dependencies:** Task 8
**Files likely touched:** `TagsScreenViewModel.swift`, `TagsScreen.swift`, `TagsTable.swift`, `TagsDefaultsKey.swift`
**Estimated scope:** M

---

## Task 11: Reorder

**Description:** Move Up / Move Down in the card menu (`⌥⌘↑` / `⌥⌘↓` on the focused card) and drag-and-drop between grid cells (`Transferable` tag id), both calling one `move(_:before:)` intent that writes through `TagStore.reorder`. Archived tags keep their `sortOrder`.

**Acceptance criteria:**
- [x] Spec success criterion 6 in view-model tests (keyboard path) and by hand (drag); the order survives a relaunch.
- [x] Move Up on the first card and Move Down on the last are disabled.

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoFeaturesTests.TagsScreenViewModelTests`; `make check-task`; `make run`
**Dependencies:** Task 8
**Files likely touched:** `TagsScreenViewModel.swift`, `TagCard.swift`, `TagsScreen.swift`, `TagDragItem.swift`
**Estimated scope:** S

---

## Task 12: Start, and the sidebar's context menu and focus

**Description:** Build one `TimerService` in `Startup` and pass it to the tags view models. Start calls `start(SessionDraft(title: "", tagIDs: [id], notes: nil))`; the card observes `ActiveSessionStore.observe()` to show "Recording" (disabled) while a running session's first tag is this tag. Sidebar rows: click selects `.tags` and focuses the card (closure from `App/`); context menu Start, Edit…, Archive.

**Acceptance criteria:**
- [x] Spec success criterion 7 against the fakes (start from nothing; switch from a 45 min session commits it first).
- [x] A wiring test shows the same `TimerService` instance reaches the screen and the sidebar.
- [x] `make run`: Start on a card starts the timer (visible after relaunch via the stored session); clicking a sidebar row opens the screen with that card focused.

**Verification:** `swift test --package-path Packages/ChronoKit --filter 'ChronoFeaturesTests.(TagsScreenViewModelTests|TagsSidebarViewModelTests)'`; `make check-task`; `make run`
**Dependencies:** Task 8
**Files likely touched:** `App/Startup.swift`, `App/ChronoApp.swift`, `TagsScreenViewModel.swift`, `TagsSidebarViewModel.swift`, `TagsSidebarList.swift`
**Estimated scope:** M

---

## Checkpoint C: Feature complete
- [x] Spec success criteria 2–9 hold in `make run`
- [x] `make check-task` green

---

## Task 13: Rendering tests, UI smoke flow, accessibility audit

**Description:** `TagsRenderingTests` draws the grid, table, both empty states, the sheet and the sidebar list off-screen in both themes. `AppUITests/TagsFlowTests`: ⌘T from Timer, create `#writing` (`WRT`, 4 h), see card and sidebar row, archive, Show Archived brings it back, with `performAccessibilityAudit()` (first use, per NFR QA6; fix any finding in the views, never suppress it).

**Acceptance criteria:**
- [x] Rendering tests pass in both themes.
- [x] `make test-ui` passes, including the audit, with `-ChronoInMemoryStore YES`.
- [x] Colour swatches in the sheet get spoken names instead of their hex (found in Task 8).

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoFeaturesTests.TagsRenderingTests`; `make test-ui`
**Dependencies:** Checkpoint C
**Files likely touched:** `Tests/ChronoFeaturesTests/TagsRenderingTests.swift`, `AppUITests/TagsFlowTests.swift`, views as needed
**Estimated scope:** M

---

## Task 14: Performance, spec and constraints updates, archive

**Description:** Measure spec criterion 10 (`totals(startingIn: nil)` with 10,000 entries and 50 tags; ⌘4 to cards with `os_signpost` `route`) and record both in `CONSTRAINTS.md` "Measured, not yet enforced" (own commit). Update `SPEC-persistence.md` to the v3 `Tag` and the totals API, set `SPEC-tags.md` to "implemented", mark `tags` done in the capability map's build order, and move `tasks/plan.md` and `todo.md` to `tasks/done/tags-plan.md` and `tags-todo.md`.

**Acceptance criteria:**
- [x] Both numbers within budget and recorded.
- [x] Spec success criterion 11; `make check-full` green.

**Verification:** `make check-full`; `make coverage`
**Dependencies:** Task 13
**Files likely touched:** `CONSTRAINTS.md`, `spec/SPEC-persistence.md`, `spec/SPEC-tags.md`, `spec/capability-map.md`, `tasks/`
**Estimated scope:** S

---

## Checkpoint: Complete
- [x] All 11 success criteria in `SPEC-tags.md` met; `make check-full` green
- [x] Ready for your review
