# Plan: command-palette

Source spec: SPEC-command-palette.md

Status: planned 2026-12-06, written autonomously (no approval gate: the goal says to continue without you). The advisor's review of this plan stands in for your approval; its findings (modals opening over the palette, Esc, stale pending action, untitled entries, pre-folded search, a concrete T4 test) are folded in.

## Order and why

Riskiest first, but the risks here are in the view layer (focus, arrow keys, sheet over the shell), which can't be proven while the screen is locked. So: the pure search and the view model first (fully testable with fakes), then the shell slot and the view, then wiring and the flow. Anything that can't be proven goes on the spec's Unverified list.

Dependencies: `ChronoCore/Search` (pure) ← `CommandPaletteViewModel` (uses `Stores`, `ShellRoute`, injected `Actions`) ← view ← `App/PaletteWiring`. The `sheet` slot in the shell and the `focus` change in tags are small and independent. No new package, entitlement or store method.

## Tasks

- **T1 `SearchTerms` (pure).** `ChronoCore/Search/SearchTerms.swift` plus tests: empty, one term, several (all must match), case, diacritics, whitespace, no fields.
- **T2 Tags: `focus` reveals an archived tag.** Test first in `TagsScreenViewModelTests`. SPEC-tags note.
- **T3 `CommandPaletteViewModel` and items.** `PaletteItem`, `PaletteSection`, the view model per spec D3–D8 (load once, filter on `query`, limits, order, highlight, `move`, `choose`, run-after-dismiss, `canPresent`, load failure). `Actions` injected. Entries sorted newest first and folded once at load. `present()` drops a stale pending choice. Tests with the in-memory stores. ≥ 90% coverage of `CommandPaletteViewModel.swift`. Checkpoint A after this.
- **T4 Shell slot.** `ShellSheet`, `ShellContent.sheet`, `RootView` presents it. Test only that an empty `ShellContent` has `sheet == nil`; presentation is left to the UI flow (Unverified).
- **T5 View.** `CommandPaletteSheet`, `PaletteRow`, `PaletteKeyMonitor` (↑/↓ and Esc), strings (catalog), identifiers, symbols, previews in both themes, rendering tests (results, none, failure). Names read in full for VoiceOver (D9).
- **T6 Wiring.** `App/PaletteWiring.swift`: the view model from the stores and the other modules' actions (route select, tag focus, tracker edit), `canPresent` from the key window's attached sheet; `tracker.screen.otherEditorIsOpen` composed as `timeline.isEditorOpen || palette.isPresented` (one assignment, with TimelineWiring) and the `newTag` handler guarded the same way; registers `openCommandPalette`, fills `ShellContent.sheet`. `make generate`, build, in-memory probe: present, type, choose, in the log.
- **T7 Performance and the UI flow.** In `PerformanceTests`: loading 10,000 entries and tags, and one filter pass (< 150 ms and < 50 ms). `AppUITests/PaletteFlowTests` as in the spec (compiled, not run while locked).
- **T8 Close-out.** CONSTRAINTS numbers, spec status and implementation notes, decision log (D2, D4, D1 the attached-sheet test, the shell slot, the archived focus), "Left for you to check", capability-map and V1-complete note, snapshot `refs/snapshots/command-palette`, archive plan and todo.

## Checkpoints

A after T3 (advisor), B after T7 (advisor, then the final overall review).

## Risks

- Focus and arrow keys in the sheet (T5): unprovable while locked; the local key monitor is the known-good pattern here; listed Unverified.
- A sheet over a sheet: `canPresent` (T6) and run-after-dismiss (T3) are the guard.
- Entry editor opened through the tracker from another route (T6/T7): listed Unverified; the flow covers it once it can run.
- Never launch the app on the real database; probes use `-ChronoInMemoryStore YES`.
