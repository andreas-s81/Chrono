# Spec: menu-bar — V1

Status: implemented; the UI flows pass. See "Unverified" for what they cannot reach.

Module id: `menu-bar` (capability map row 9). Depends on: `timer-core`, `schedule`, `design-system`, `app-shell`, and it reuses `tracker`'s `TimerControlsViewModel` (D6). Inherits `SPEC-foundation.md`; only differences and additions are written here.

Visual source of truth: `spec/stitch_macos_personal_time_tracker/chrono_menu_bar_popover_idle_state/` and `chrono_menu_bar_quick_timer_popover/`. The fake menu bar, "Workspaces" sidebar and "Chrono Dashboard" behind them are not built (capability map interpretation 10).

## Objective

Track time without the main window: see the running clock in the menu bar, press a global shortcut, type what you're doing, press Return.

**In scope:** a status item with a live label; its popover (idle and recording); a global shortcut that opens and closes it; choosing that shortcut in Settings; launching Chrono at login (D18); the toolbar's quick-start hint.

**Not in scope:** tags in the popover; recent sessions; countdown or fixed-length timers; hiding the Dock icon; removing the status item; a free-form shortcut recorder.

## Decisions

Marked **!** where they depart from the design or an earlier document.

| # | Question | Decision |
|---|---|---|
| D1 **!** | `MenuBarExtra`, popover or panel | **`NSStatusItem` and a non-activating `NSPanel`** anchored under it. `MenuBarExtra` is out: the macOS 27.2 SDK has no API to open or close its window from code, so a global shortcut could not toggle it (foundation decision 5 names `NSStatusItem` as the fallback). An `NSPopover` is out too (D17). macOS 27's `NSStatusItem.expandedInterfaceDelegate` was checked and not used: it has no call to begin a session from code. The panel has no popover arrow. |
| | Wording | "Popover" below means this panel. |
| D2 | Global shortcut | Carbon `RegisterEventHotKey` (needs no permission and no new entitlement). Default **⌥Space**; it opens the panel and closes it. Checked in the sandboxed build: registration succeeds for every choice in D3. **Not checked:** that the key press then arrives. ⌃⌥Space also registered successfully although macOS itself uses it, so success does not mean the key will arrive: **Chrono does not detect conflicts**. |
| D3 **!** | Changing the shortcut | A "System & Shortcuts" card on Settings' General & Shortcuts tab (⌘,, the `shortcuts` slot): Launch at Login (D18) first, then a Quick Start Shortcut row of fixed choices: ⌥Space, ⌥⇧Space, ⌃⇧Space, ⌃⌥⌘Space, No Shortcut. Applies and saves at once, like everything on that screen (schedule D1). No recorder. ⌃⌥Space is not offered: macOS uses it for input sources. Under it, a line that Shortcuts, Spotlight and `chrono://` links can start, stop and pause the timer (automation D13). If registering returns an error the card says so; that is rare and is not conflict detection (D2). The card has its own view model and doesn't touch the screen's draft or its Save button. |
| D4 | The label | A timer symbol and: "Ready" when idle; `HH:MM:SS` while running (`DurationFormat.clock`, as timer-core D6 requires); the frozen clock with a pause symbol when paused. Monospaced digits. VoiceOver reads "Chrono", the state and the time in minutes. |
| D5 **!** | Ticking | An async sleep to the next whole second of active time, **only while running**, instead of `TimelineView` (NFR AR7). Hosting a SwiftUI `TimelineView` inside the status button is possible but means managing its width by hand and losing the button's own highlighting; a sleep that is injected can also be tested without drawing, which matters while nobody can look at the menu bar. Idle and paused sleep nothing (QA2). |
| D6 **!** | Commands | The popover uses its **own instance** of `tracker`'s `TimerControlsViewModel`, so starting, pausing, the title rules (tracker D5), the lunch and too-short questions (tracker D8) and naming the session (tracker D19) are written once. Its own instance, so a question asked in the popover doesn't also appear on the main window. It lives as long as the app (only the views are rebuilt), so an idle title typed and closed is still there next time; it is separate from the main window's draft. |
| D7 | Questions | Shown inside the popover, in place of the buttons (no alert on a popover). Esc means the safe answer (Cancel / Keep Running), and so does closing the panel any other way, so no stale question waits at the next opening. A command that fails is also shown inside the panel, until the next command or closing. |
| D8 | Idle state | Header "Idle · Ready to track"; clock 00:00:00; field "What are you working on?" **focused when the popover opens**; Return or **Start** starts. |
| D9 **!** | Design's "⌥Space" on Start, and "25m" | The button shows ↵, not ⌥Space (⌥Space closes the popover). The "25m" button is not built: the approved capability map lists no countdown, and Chrono has no countdown timers. The "EST" beside the running clock is not built. |
| D10 | Recording state | Header badge "Recording active" or "Timer paused" (the design system's words); clock; the title, editable in place (no field focused on opening); **Pause**/**Resume**, **Stop** (logs, with tracker D8's questions), trash (**Discard**, asks first). |
| D11 | Space in the popover | Pauses and resumes when no text field has focus, as on the tracker screen (app-shell "No bare-key menu equivalents"). |
| D12 | Today's Work | The sidebar footer's figure and target (`WorkTargetViewModel`), with a progress bar; "day off" without a target, and the kind of a marked day (`0h / Vacation`, `0h / 8h · TOIL`; schedule D30). |
| D13 | Header buttons | Open Full Window (shows the main window, also after it was closed) and Settings (the window on Settings). Both close the panel, activate Chrono and use the same `openWindow` action as Window › Chrono, taken from the app's commands, which exist whether or not a window does. Probed in the running app: the action is there at launch and brings back a window closed from code. |
| D14 | Closing | Esc, the shortcut, the status item, or a click elsewhere. The typed title of a running session is saved on closing; an idle draft is kept (D6). The panel's views are built when it opens and released when it closes, so nothing ticks while hidden. |
| D15 | Toolbar hint | The shell's `quickStartHint` slot: state dot, keycap of the chosen shortcut, "quick start". Nothing with No Shortcut. |
| D16 | UI tests | An in-memory launch registers no global shortcut, so tests never take ⌥Space from you. The status item is real, but **XCUITest cannot see it** (`statusItems` is empty, also in Control Center). So `-ChronoOpenMenuBarPanel YES` (honoured only with `-ChronoInMemoryStore YES`) opens the panel at launch; the panel's window is titled "Chrono Quick Start". |
| D17 | Activation | Opening the panel **does not activate Chrono**: the app you are in stays in front and Chrono's main window stays where it is, while the panel takes the keyboard (a non-activating panel that can become key, as launchers do). With an `NSPopover` Chrono would have to activate to receive typing, which brings its main window over your work. Probed in the running app with the screen locked: opening the panel did **not** activate Chrono, the panel was visible under the item and its text field was the first responder. Whether the panel becomes the key window and receives typing is **not verified** (nothing can be key while locked). If the panel turns out not to take typing, the fallback is to activate Chrono when it opens and accept that the window comes forward. |
| D18 | Launch at Login | A switch on the System & Shortcuts card (D3): "Launch at Login", "Open Chrono when you log in to your Mac." **Off by default**: Chrono never registers itself, only the switch does. **The system is the source of truth**, not a setting: you can also remove Chrono under System Settings › General › Login Items, so the switch shows `SMAppService.mainApp.status`, read when the card appears and whenever Chrono becomes active; nothing is stored. Port `LoginItem` in `ChronoCore` (`status() -> LoginItemStatus`, `setEnabled(_:) throws`; `.enabled`, `.disabled`, `.requiresApproval`, `.unavailable`), adapter `SystemLoginItem` in `ChronoSystem` (`ServiceManagement`), fake in `Fakes/`; an in-memory launch uses the fake, so tests never register a real login item. `.requiresApproval`: the switch reads on, and the row says "Allow Chrono under Login Items in System Settings" with **Open System Settings** (`SMAppService.openSystemSettingsLoginItems()`). A failed register or unregister shows the reason in the row and the switch returns to the real status; `.unavailable` disables it with a one-line reason. At login Chrono starts like any launch: the main window opens and the status item appears. No entitlement is needed. |

## Design

**`ChronoCore/MenuBar`** (pure): `LoginItem` and `LoginItemStatus` (D18) with a fake, `HotKeyChoice` (the choices of D3, `Codable`), `HotKeyRegistrar` (`@MainActor` protocol: register a choice with an action, returning whether it worked; registering replaces the previous one) with a fake, `StatusClock.untilNextSecond(active:)`.

**`ChronoSystem`**: `CarbonHotKeyRegistrar`; `SystemLoginItem` (D18); `StatusItemController` (owns the status item and the panel; takes a closure that makes the content view controller, and a closure for "closed"; shows a symbol, text and accessibility label); `PanelPlacement` (pure: where the panel goes under the item, kept on screen), which is unit-tested. The rest is thin and listed under manual checks.

**`ChronoFeatures/MenuBar`**:
- `StatusLabelViewModel`: follows the session; produces the label (D4); ticks (D5) with an injected sleep.
- `QuickStartViewModel`: loads, saves and registers the shortcut (D3), reports failure.
- `LoginItemViewModel`: reads the login item's status; the card asks it again when it appears and when the scene becomes active; switches it, reports failure (D18). `SystemShortcutsCard` (D3) holds its row.
- `MenuBarPanel` (views for D7–D13), `QuickStartCard`, `QuickStartHint`, `MainWindowOpener` (D13).

**Changes to other modules:** `ScheduleScreen` takes an optional extra card for the side column (D3); `SpaceKeyMonitor` takes whether to release a focused field when it appears (the idle popover keeps its focus); `ShellCommands` hands its `openWindow` action to the app (D13).

**Wiring (`App/`)**: `MenuBarModule` builds the registrar and the login item (fakes when in-memory) and the view models at launch, and the status item once the app has finished launching; `ShellCommands` hands over its `openWindow` action for D13.

**Setting:** `menubar.hotkey` (a `HotKeyChoice`). Missing: ⌥Space. Unreadable: ⌥Space, logged, left as stored until you choose again. No migration.

## Testing Strategy (additions)

| Level | Covers |
|---|---|
| Core | `HotKeyChoice` coding; `untilNextSecond` |
| View models | label in each state and across ticks, no sleeping when idle or paused; shortcut load, change, save, failure, Off, bad stored value; login item off by default, on and off, failure reverting with the reason, approval needed, removed outside Chrono |
| Rendering | popover idle, running, paused, each question; card; hint; both themes |
| UI flow | **extends** the launch smoke test (D16): launch with the panel open, audit it, press Open Full Window, the panel is gone and the window is there; on Settings' General & Shortcuts tab, Launch at Login turns on against the fake |
| By hand | see "Unverified" below |

**Unverified** (check by hand), most important first:

1. D17: ⌥Space from another app opens the panel, the field takes typing, Return starts, and Chrono's window does not come forward. Editing shortcuts (⌘V, ⌘A) work in the field.
2. D2: the key press arrives at all.
3. The panel closes on Esc, a click elsewhere, the shortcut and the status item, without reopening itself.
4. ~~XCUITest can reach the app's own status item~~ **It cannot** (D16). Still by hand: the status item opens the panel; Open Full Window with the window closed (a click on the window to close it also closes the panel, so no flow does this).
5. Open Full Window with the window closed.
6. D18 with a Release build in `/Applications`: the switch registers Chrono under Login Items and Chrono opens at the next login; after installing a newer release (a new ad-hoc signature) it still does. If it doesn't, the row should say so (follow-up).
7. The label ticks and its width doesn't jitter; nothing wakes at idle. Partly checked by reading the real status button in the running app: it advanced every second at a constant width, and an idle app used no measurable CPU. How it looks in the menu bar is unchecked.

## Implementation notes

- The shortcut and the status item exist only after launch has finished; the view models exist from the start, because the scenes need them.
- The question words and button roles are shared with the tracker's alert (`TimerQuestionWords`). In the panel the answers sit in one row where they fit and otherwise one under the other.
- The panel clock redraws by `TimelineView`; only the status item's label uses the sleep of D5.

## Success Criteria

1. The label shows "Ready", a ticking clock while running, and a frozen clock when paused; when idle or paused nothing is scheduled.
2. The shortcut and a click on the status item both open and close the popover, without activating Chrono.
3. Idle: the field has focus; typing a title and Return starts a session with it.
4. Recording: the title can be changed; Pause/Resume, Stop (with the lunch and too-short questions) and Discard (asks) work; Space toggles when no field has focus.
5. Today's Work equals the sidebar footer.
6. Open Full Window works with the window closed; Settings lands on Settings.
7. A chosen shortcut applies at once, is remembered, and the hint follows; Off removes the hint; a failure is shown.
8. Launch at Login is off on a fresh install; on registers and off unregisters `SMAppService.mainApp`; removing Chrono under Login Items while it runs shows the switch off the next time Chrono becomes active; approval needed shows Open System Settings; a failure shows the reason and the switch returns to the real status.
9. `make check-task` green; view-model files ≥ 90%; catalog, typed identifiers, previews and rendering in both themes; no new boundary or floor finding.

## Boundaries (additions)

- **Always:** read the login item's state from the system each time; never keep it as a setting.
- **Ask first:** starting hidden or windowless at login (app-shell's window behaviour).
- **Never:** register a login item unless the user turns the switch on; register one from a test or an in-memory launch.

## Open Questions

None.
