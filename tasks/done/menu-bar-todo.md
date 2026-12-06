# Tasks: menu-bar

Each task: tests first where there is logic, `make check-fast` green after edits, unit tests green when done.
"SC n" = spec success criterion n.
**Commits wait for the UI tests** (screen locked); snapshot after the module.

- [x] T1 Panel, status item and hotkey adapters (D1, D17); probe: not activated, field is first responder, key state unverifiable while locked
- [x] T2 Core values
- [x] T3 Status label view model (SC 1)
- [x] T4 Shortcut view model (SC 7)
- [x] T5 Popover views (SC 3–5)
- [x] T6 Settings card, toolbar hint, window opening (SC 6, 7)
- [x] T7 Wiring, UI flow, rendering, smoke run (SC 2, 6)
- [x] T8 Close-out (SC 8)

## Still open (needs an unlocked screen)

- Run `ShellWindowTests` (the extended window flow and the panel's accessibility audit have never run), then
  `make check-full`.
- The "Unverified" list in `spec/SPEC-menu-bar.md`.
