# Implementation Plan: app-shell

Source spec: `spec/SPEC-app-shell.md` (approved 2026-12-05). Module map: `spec/capability-map.md` (module 4 of 13).
Conventions: `spec/SPEC-foundation.md`. Earlier modules are archived in `tasks/done/`.

## Overview

Turn the placeholder `RootView` into Chrono's main window:
- a themed sidebar with the six routes and placeholder screens;
- menus and keyboard shortcuts for navigation (⌘1–3, ⌘, and ⌘E);
- the theme toggle, saved through `SettingsStore`, and the last route, saved in `UserDefaults`;
- the action registry and disabled menu items for actions that later modules own (⌘N, Timer, ⌘K, ⌥T);
- the `ShellContent` slots;
- window behaviour: closing the window doesn't quit, and the window can be reopened.

Everything lives in `ChronoFeatures/Shell` plus the wiring in `App/`. No new dependencies, no schema change, no entitlement change.

## Architecture Decisions

- **One `RootViewModel` per app, built in `App/` at startup** and shared by `RootView` and `ShellCommands`. `AppDelegate` creates it next to the stores when `Startup` is `.ready`, so the menus and the window read the same state. If startup failed there is no model, and `ShellCommands` disables every Chrono command. The model's init becomes `RootViewModel(settings: any SettingsStore, defaults: UserDefaults)`. Previews and tests pass `InMemoryStores` and a throwaway `UserDefaults(suiteName:)`.
- **`ShellRoute` and `ShellAction` are the only tables.** Sidebar rows, menu items, keycaps and the tests iterate over them. Shortcuts are `KeyboardShortcut` values on the enums, so a test can compare them all: no bare keys and no duplicates.
- **Custom sidebar rows, not `List(selection:)`.** On macOS, a `List` selection draws the system highlight, which ignores the design's `surfaceContainer` + border row. Rows are `Button`s in a `ScrollView`, with `.isSelected` and the shortcut as the accessibility hint. The cost is no arrow-key movement between rows; ⌘-shortcuts and Tab still work. This follows the design-system rule "never use system accent or vibrancy in place of tokens".
- **The theme loads in `RootView.task { await model.load() }`**, not in `init`. The tests can then await it, and the window draws Obsidian until the in-process store answers. The save runs after the theme has already changed. A failure sets `model.saveError`, which `RootView` shows as an `.alert`.
- **The last route is read once in `init` and written in `selectedRoute`'s `didSet`.** UI tests force the starting route with the launch argument `-shell.lastRoute tracker`. `UserDefaults`' argument domain takes precedence, so no extra parsing is needed in `AppConfiguration`.
- **The action registry is plain state on the model.** It is a `[ShellAction: ShellActionHandler]` dictionary. Menus read `model.handler(for:)` through Observation, so a handler registered later enables its item at once. Nothing registers in this module, so every action stays disabled. A test registers stubs.
- **`ShellContent` is a value passed into `RootView(model:content:)`**, defaulting to empty. `App/` passes `ShellContent()` for now. Later modules add their entries in `App/` wiring.
- **Window:** `.defaultSize(1280, 820)` and `.windowResizability(.contentMinSize)` with a 900×600 minimum frame on the root. `AppDelegate.applicationShouldTerminateAfterLastWindowClosed` returns `false`. Route commands call `openWindow(id: "main")` before selecting, which shows the window if it is closed and focuses it if it is open.

## Dependency Graph

```
T1 ShellRoute + model selection + sidebar + placeholder screens
 │
T2 ShellCommands (View menu, ⌘,) + shared model in App + UI flow 2
 │
T3 Last route in UserDefaults
 │
T4 Theme load/save/error in the model ──→ T5 Toolbar, View › Theme, alert, UI flow 3
 │
T6 Action registry + File/Timer/⌘K menus + New Log button      (needs T2's commands, T5's toolbar)
 │
T7 ShellContent slots                                         (needs T1's sidebar and detail)
 │
T8 Window behaviour: close keeps running, reopen, startup-failed commands, UI flow 4
```

T6 and T7 are independent of each other; they run in sequence because both edit `RootView`.

## Task List

### Phase 1: Navigation
- [x] Task 1: Routes, sidebar and placeholder screens
- [x] Task 2: Navigation menus and shortcuts, with the model shared by window and menus
- [x] Task 3: Reopen on the last route

### Checkpoint A: navigation
- [x] `make check-task` green, with UI flows 1–2
- [x] `make run`: clicking and ⌘1/⌘2/⌘3/⌘,/⌘E switch routes; quitting on Analytics and relaunching opens on Analytics (your check, 2026-12-05)
- [x] Spec criteria 2, 3 and 7 checked

### Phase 2: Theme
- [x] Task 4: Theme choice saved and loaded
- [x] Task 5: Theme toolbar, View › Theme and the save-error alert

### Checkpoint B: theme
- [x] `make check-task` green, with UI flows 1–3
- [x] `make run` in both themes; relaunch keeps the theme (criterion 6) (your check, 2026-12-05)

### Phase 3: Extension points
- [x] Task 6: Action registry and the disabled action menus
- [x] Task 7: `ShellContent` slots

### Phase 4: Window
- [x] Task 8: Closing keeps Chrono running; reopening the window

### Checkpoint C: module complete
- [x] All 10 success criteria in `spec/SPEC-app-shell.md` checked off with evidence
- [x] **Your visual review** of the running app in both themes against `screen.png` (criterion 1). Accepted differences go into the spec's Resolved Decisions.
- [x] `CONSTRAINTS.md` "Measured" table updated: UI flows 1 → 4, test count, `ChronoFeatures` coverage (83.1% accepted as the new baseline)
- [x] `make check-full` green; commit with your OK; mark the spec implemented; move these files to `tasks/done/app-shell-*.md`

## Risks and Mitigations

| Risk | Impact | Mitigation |
|------|--------|------------|
| SwiftUI quits the app when the only `Window` scene closes, or the Dock click doesn't reopen a closed `Window` | High: criterion 8 fails | T8 tests both cases. If the Dock click doesn't reopen it, `AppDelegate.applicationShouldHandleReopen` calls an injected open-window closure that `ChronoApp` sets from `openWindow`. |
| ⌘E collides with the system Edit › Find › "Use Selection for Find" item | Med: ⌘E does the wrong thing | T2 checks the running menu bar. If there's a collision, Chrono's View command wins by replacing the `.textEditing` find group's ⌘E item. Unit tests can only check Chrono's own table. |
| `Commands` don't refresh when the model's Observation state changes (enabled state, theme checkmark) | Med: stale menus | Read the model inside the `Commands` body. Fall back to `@Bindable`/`FocusedValue` if a spike in T2 shows stale items. |
| UI tests depend on state left over from earlier runs (last route, theme) | Med: flaky flows | `-shell.lastRoute tracker` plus the in-memory store on every launch. The theme lives in the in-memory store, so it starts at Obsidian. |
| macOS asks for Accessibility access for `ChronoUITests-Runner` | Low | Already known from earlier modules. Warn you before the first `make test-ui` that adds new flows. |
| `RootViewModel` init changes break the existing preview, rendering test and `ChronoApp` wiring | Low | T1 updates all call sites in the same task. |

## Open Questions

None that block the work. Spec Open Question 1 (who fills the sidebar footer) is decided in `SPEC-schedule.md`; this module only provides the slot.
