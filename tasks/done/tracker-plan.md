# Plan: tracker

Source spec: `spec/SPEC-tracker.md` (draft, written autonomously 2026-12-06, pending review).

## Order and why

Risk first: Space as a timer key (D7) can only be wrong on screen, and the screen is locked, so it is proven first with
real key events sent to an off-screen window. Then the pure rules, then view models, then views, then wiring.

```
timer-core addition ─┐
Space proof ─────────┼─ Tracker rules ─ TimerControls ─ screen ─ tag picker ─ editor ─ wiring + flow ─ close-out
```

## Tasks

| # | Task | Acceptance | Verification |
|---|---|---|---|
| T0 | `timer-core`: `activeDuration(of:upTo:)`, one command at a time, `expecting:`, `apply(SessionEdit)`; own snapshot `refs/snapshots/tracker-timer-core` | spec paragraphs hold | `--filter TimerEntryUpTo|TimerServiceTurns` |
| T1 | Space proof: minimal `TimerControlsViewModel`, hero field and buttons, focus-scoped key handling | Space toggles; typing a space in the field doesn't; the field doesn't take focus on appear | `--filter TrackerKeyboard` (real `NSEvent`s to a window) |
| T2 | `ChronoCore/Tracker`: `TrackerLimits`, `DayLog`, `DayStats`, `ManualEntry` | D1–D4, D10, D11, D15 | `--filter DayLog|DayStats|ManualEntry` |
| T3 | `TimerControlsViewModel` complete, `TimerQuestions`, command registration, recording dot | SC 1–3, 9, 10 | `--filter TimerControls` |
| T4 | `TrackerViewModel` and screen: hero, tiles, log, rows, filter, delete, shortcut bar | SC 4, 5 | `--filter TrackerViewModel` |
| T5 | Tag chips and picker, ⌥T | D6 | `--filter TagPicker` |
| T6 | `EntryEditorViewModel` and sheet (manual, entry, session) | SC 6–8 | `--filter EntryEditor` |
| T7 | App wiring, seed launch argument, `TrackerFlowTests`, rendering, previews, performance | SC 10, 11 | `--filter TrackerRendering|TrackerPerformance`; `build-for-testing` |
| T8 | Close-out: docs, numbers, decision log, snapshot, archive | SC 12 | `make check-fast`, `make test-unit`, `make coverage` |

Checkpoints: after T1 (is the key approach sound?), after T4 (screen renders against the design), before T8.

## Risks

- Space: start with SwiftUI key handling on the screen's focusable container. A bare-Space `keyboardShortcut` is a key
  equivalent, which AppKit offers before text fields, so it is only the thing to disprove. Fallback: a local `NSEvent`
  monitor in a tracker view (allowed: CONSTRAINTS bans AppKit only in view models).
- An off-screen window is not a key window. Timebox the in-process proof; if events can't reach the handler there,
  `TrackerFlowTests` is D7's only proof, and that waits for an unlocked screen.
- Duplicate English strings fail `catalogMatchesSource`: grep the catalog before adding; share in `SharedStrings`.
- The UI flow's seeded session must not have started yesterday: right after midnight the flow waits.
- UI flows can't run while the screen is locked (decision D10).

## Outcome (2026-12-06)

- Space: went straight to the local `NSEvent` monitor instead of trying `onKeyPress` first; reason in the spec's
  implementation notes. The off-screen proof works: events sent through `NSApplication` reach the monitor.
- T3–T6 were built view models first, then all views together, not as separate vertical slices.
- Changes outside the module: see `tasks/decisions-autonomous.md`, "Tracker".
- All tasks done except running the UI flow (screen locked).
