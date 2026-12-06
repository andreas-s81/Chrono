# Tasks: tracker

Each task: tests first, `make check-fast` green after edits, unit tests green when done. "SC n" = spec success criterion n.
Filter: `swift test --package-path Packages/ChronoKit --filter '<filter>'`.
**Commits wait for the UI tests** (screen locked, `decisions-autonomous.md` D10); snapshot after the module.

- [x] T0 `timer-core` additions (D2, D19), own snapshot
- [x] T1 Space and focus proof
- [x] T2 Tracker rules in `ChronoCore/Tracker`
- [x] T3 Timer controls, questions, commands, recording dot (SC 1–3, 9, 10)
- [x] T4 Screen and its view model (SC 4, 5)
- [x] T5 Tag chips and picker (D6)
- [x] T6 Editor (SC 6–8)
- [x] T7 Wiring, UI flow (written, **not run**), rendering, performance (SC 10, 11)
- [x] T8 Close-out (SC 12)

## Still open (needs an unlocked screen)

- [ ] `make check-full` green, including `TrackerFlowTests` (written and compiled, never run).
- [ ] Commit this module after the ones before it (order in `tasks/decisions-autonomous.md`).

Unverified assumptions, most likely to break first:

1. After Return in the focus field, `focus = nil` really takes the keyboard out of the field, so Space toggles. The
   unit test only proves that Space passes through while a field has focus. If the flow's first Space types a space,
   call `window.makeFirstResponder(nil)` in `onSubmit`.
2. The `tracker.title` identifier lands on the editable field, not its container.
3. ⌥T and ⌘N from another screen: the popover and the sheet present although their state is already set when the
   screen first appears.
4. The rows' edit buttons are what the flow counts (`tracker.row.edit`).
5. The accessibility audit of the tracker and the editor.

