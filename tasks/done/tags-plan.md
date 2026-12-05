# Implementation Plan: tags

Source spec: `spec/SPEC-tags.md` (approved 2026-12-05). Module map: `spec/capability-map.md` (module 7 of 13; built before `schedule`, which takes migration `"v4"`).
Conventions: `spec/SPEC-foundation.md` and `CONSTRAINTS.md`. Earlier plans are archived in `tasks/done/`.

## Overview

Make tags a first-class part of Chrono:
- **data:** four new `Tag` fields with validation (migration `"v3"`), and a totals API that counts entries by start and can be observed;
- **pure rules:** week interval, progress, filter, default colour, two duration formats, and a day-change source shared with `schedule`;
- **UI, in vertical slices:** the sidebar list first (the smallest visible slice), then the screen read-only, the create/edit sheet, archive and delete, filter and table, reorder, and Start.

## Architecture Decisions

- **Data before UI, then one visible slice at a time.** Tasks 1–3 change shared types (`Tag`, `EntryStore`) that ripple through fakes, fixtures and contract tests; doing them first keeps that ripple small. From Task 6 on, each task ends with something visible in `make run`.
- **Migration `"v3"` is written in one task (Task 2)**, so it is final the moment it exists. Still: no `make run` against the on-disk store until Task 2 is green, so a half-written `"v3"` never runs on real data.
- **`totalActiveDuration(byTagIn:)` is replaced, not kept beside the new API** (CC9: one home per rule). Its contract assertions about overlap counting test a behaviour D4 removes, so they are listed in `CONSTRAINTS.md` "Retired tests" with `SPEC-tags.md` D4, **in their own commit before Task 3's code** (`CLAUDE.md`: constraint changes go in their own commit). The other assertions move to `totals(startingIn:)`.
- **`observeTotals` uses one GRDB `ValueObservation` over both aggregate queries**, so the tiles, the cards and the sidebar never disagree mid-update.
- **`Tag`'s new fields get defaults in its initialiser** (`nil`), so existing call sites, fakes and `PreviewFixtures` compile unchanged; fixtures gain the design's five tags with codes, kinds and targets in Task 6 for previews.
- **`TimerService` is first created in `App/` by this module** (Task 12): no module has wired it yet. One instance per app, built in `Startup` next to the stores, and later shared with `tracker` and `menu-bar`.
- **Wiring stays in `App/`.** The `newTag` handler, the sidebar's "select `.tags` and focus a tag" and the screen's presentation request are closures built in `ChronoApp`/`Startup`; `ChronoFeatures/Tags` never names a `Shell` type, and `Shell/` never names a `Tags` type.
- **`ChronoSystemTests` is added** (Task 5) for `SystemDayChangeSource`. It is a new test target in `Package.swift`, not a dependency.
- **One screen view model plus a small editor and sidebar model** (spec "Screens"). If `TagsScreenViewModel` approaches the 250-line limit (NFR CC2), archive/delete/reorder move into a `TagsCatalogActions` helper it owns.

## Dependency Graph

```
T0 Retired tests rows for D4 (own commit)
 │
T1 Tag fields + validation (pure) ── T2 Migration v3 + both tag stores
                                       │
T3 totals(startingIn:) + observeTotals (replaces totalActiveDuration)
 │
T4 Tag rules + formats + LogCategory.tags      T5 DayChangeSource (core, fake, system, test target)
 └──────────────────────┬────────────────────────┘
                 ── Checkpoint A ──
T6 Sidebar list slot (first visible slice)
 │
T7 Screen, read-only: header, tiles, grid, empty state
 │
T8 Create / edit sheet + ⌘T, sidebar +, ghost card
                 ── Checkpoint B ──
T9 Archive, unarchive, delete with confirmation, Show Archived
T10 Filter, table view, view-mode memory
T11 Reorder: drag + Move Up/Down
T12 Start (TimerService wired) + sidebar context menu and focus
                 ── Checkpoint C ──
T13 Rendering tests, UI smoke flow, accessibility audit
T14 Performance, spec and constraints updates, archive
```

T9–T12 depend on T8 but not on each other; they are done in order because they share `TagsScreenViewModel` and the card view.

## Task List

### Phase 0: Constraint change (own commit)
- [x] Task 0: Retired-tests rows for the overlap-counting assertions (D4) — not needed, no assertion depended on overlap counting

### Phase 1: Data and rules
- [x] Task 1: `Tag` gains short code, summary, kind and weekly target, with validation
- [x] Task 2: Migration `"v3"` and both tag stores
- [x] Task 3: `totals(startingIn:)` and `observeTotals` replace `totalActiveDuration`
- [x] Task 4: Tag rules, formats and `LogCategory.tags`
- [x] Task 5: `DayChangeSource` with fake and system adapter

### Checkpoint A: Data and rules
- [x] `make check-task` green; `ChronoCore`/`ChronoData` coverage ≥ 95%
- [x] `make run` on the real store migrates to `"v3"` and the app still opens

### Phase 2: First visible slices
- [x] Task 6: Sidebar projects list
- [x] Task 7: Projects & Tags screen, read-only
- [x] Task 8: Create / edit sheet and its three entry points

### Checkpoint B: Create and see tags
- [x] Create a tag with ⌘T, see it as a card and in the sidebar; edit it
- [x] Review with you before Phase 3

### Phase 3: Managing tags
- [x] Task 9: Archive, unarchive, delete
- [x] Task 10: Filter, table view, view-mode memory
- [x] Task 11: Reorder
- [x] Task 12: Start, and the sidebar's context menu and focus

### Checkpoint C: Feature complete
- [x] Spec success criteria 2–9 hold in `make run`

### Phase 4: Proof and close-out
- [x] Task 13: Rendering tests, UI smoke flow, accessibility audit
- [x] Task 14: Performance, spec and constraints updates, archive

### Checkpoint: Complete
- [x] All 11 success criteria in `SPEC-tags.md` met; `make check-full` green
- [x] Ready for your review

## Risks and Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Changing `Tag` and `EntryStore` ripples through fakes, fixtures and many tests | Med | Defaults on the new `Tag` fields; Task 3 changes one protocol method and its two implementations in one task; contract suites run on both stores |
| The floor guard flags the rewritten totals tests as "weakened" | Med | Task 0 lists exactly the retired assertions with D4 first, in its own commit; everything else moves over 1:1 |
| Drag-and-drop reordering in a `LazyVGrid` is fiddly (drop position, animation, accessibility) | Med | Move Up/Down (Task 11) is the accessible path and is tested in the view model; drag calls the same `reorder` intent, so only the gesture is UI-specific |
| `observeTotals` re-runs two aggregates over 10,000 entries on every entry change | Low | Both use the `startedAt` index; Task 14 measures under 50 ms; the budget is in `CONSTRAINTS.md` |
| Week rollover never fires in tests or fires twice | Low | `ManualDayChangeSource` drives tests; the system adapter merges day and time-zone notifications into one stream |
| `TimerService` lifetime: two instances would race | Med | Built once in `Startup`, passed by reference; a `StoresWiringTests`-style test asserts one instance reaches both the screen and the sidebar |

## Open Questions

None.
