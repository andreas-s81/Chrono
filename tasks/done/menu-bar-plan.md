# Plan: menu-bar

Source spec: `spec/SPEC-menu-bar.md` (draft, written autonomously 2026-12-06, pending review).

## Order and why

Risk first. The two things that can sink the module are system behaviour: the global shortcut and a panel that takes
typing without activating the app. Registration is already probed (D2); the panel comes first, as far as it can be
shown without a screen. Then the pure values, the view models, the views, and the wiring.

```
T1 panel + hotkey adapters ─┐
T2 core values ─────────────┼─ T3 label VM ─┬─ T5 popover views ─┬─ T7 wiring + flow ─ T8 close-out
                            └─ T4 shortcut VM ─ T6 card, hint ───┘
```

## Tasks

| # | Task | Acceptance | Verification |
|---|---|---|---|
| T1 | `ChronoSystem`: `ChronoPanel` (non-activating, can become key, Esc and resign-key close), `PanelPlacement`, `StatusItemController`, `CarbonHotKeyRegistrar` | D1, D17 as far as testable | `--filter PanelPlacement|ChronoPanel`; build |
| T2 | `ChronoCore/MenuBar`: `HotKeyChoice`, `HotKeyRegistrar` + fake, `StatusClock` | D3 choices round-trip; next-second maths | `--filter HotKeyChoice|StatusClock` |
| T3 | `StatusLabelViewModel` | SC 1 | `--filter StatusLabel` |
| T4 | `QuickStartViewModel` | SC 7 | `--filter QuickStart` |
| T5 | Popover views and its view model for today's focus; `SpaceKeyMonitor` flag; inline questions | SC 3, 4, 5 | `--filter MenuBarRendering|TrackerKeyboard` |
| T6 | Settings card (slot on `ScheduleScreen`), toolbar hint, `ShellCommands` hands over `openWindow` | SC 6, 7 | `--filter MenuBarRendering|ShellMenuItem` |
| T7 | `App/MenuBarWiring`, fakes when in memory, UI flow extension, previews, smoke run | SC 2, 6 | `build-for-testing`; smoke run on the in-memory store |
| T8 | Close-out: docs, numbers, decision log, snapshot, archive | SC 8 | `make check-fast`, `make test-unit`, `make coverage`, `make release` |

Checkpoints: after T1 (does the adapter shape hold under strict concurrency?), before T8.

## Risks

- Panel focus and activation (D17) cannot be verified with the screen locked. Fallback named in D17.
- Clicking the status item while the panel is open: the panel resigns key and the click reopens it. Handle by
  ignoring resign-key when the pointer is over the item.
- A panel sized by its content grows from its bottom-left corner; re-place it on every resize.
- Strict concurrency with Carbon's C callback: one app-wide handler hopping to the main actor.
- Unit tests must not create a status item or register a real shortcut.
- Duplicate English strings fail `catalogMatchesSource`: share in `SharedStrings`.
