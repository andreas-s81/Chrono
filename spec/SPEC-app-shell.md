# Spec: app-shell — V1

Status: implemented (2026-12-05)
Module id: `app-shell` (see `spec/capability-map.md`). Depends on: `design-system`.
Inherits tech stack, commands, layout, code style, testing and boundaries from `spec/SPEC-foundation.md`. Only differences and additions are listed here.
Visual source of truth: the sidebar, title bar and window chrome in `spec/stitch_macos_personal_time_tracker/screen.png` and `code.html`; shortcut map in section 4 of `chrono_full_app_documentation_package.txt`.

## Objective

Give Chrono its main window: a themed `NavigationSplitView` with a sidebar that reaches every screen, a toolbar, the app's menus and the in-app keyboard shortcuts. Later modules only plug their screens and sidebar content into it. They never edit the shell to add themselves.

Done looks like this:
- the window shows the sidebar from the design (Workspace, System, footer), and every route opens a screen, a placeholder until its module lands;
- ⌘1, ⌘2, ⌘3, ⌘4, ⌘, and ⌘E switch routes, from the keyboard and from the menus;
- the theme can be switched from the toolbar and the View menu, recolours the window at once, and is remembered across launches;
- closing the window leaves Chrono running, and it can be reopened;
- the actions that belong to later modules (New Log ⌘N, timer commands, ⌘K, ⌥T) already sit in the menus, disabled until a module handles them.

**In scope:** routes and sidebar, slots for other modules, toolbar, menu commands, the action registry behind them, theme choice and its persistence, the last-route memory, window behaviour (size, close, reopen), and placeholder screens.

**Not in scope** (owned elsewhere):
- the content of every screen (`tracker`, `timeline`, `analytics`, `tags`, `schedule`, `data-portability`);
- the Active Tags list and the Projects & Tags count (`tags`, through the slots);
- the "Today's Target" footer card (`schedule` or `tracker`, through the slot; decided in whichever spec comes first);
- the recording dot on Live Tracker (`tracker`, through the slot);
- what the timer, New Log, ⌘K and ⌥T actions do (`tracker`, `command-palette`);
- the global ⌥Space hotkey and the status item (`menu-bar`).

## Routes

One enum is the single table of screens. The sidebar, the View menu, the shortcut hints and the tests all read from it.

| Route (`ShellRoute`) | Raw value | Sidebar section | Title | Symbol | Shortcut | Filled by |
|---|---|---|---|---|---|---|
| `.tracker` | `tracker` | Workspace | Live Tracker | `stopwatch` | ⌘1 | `tracker` |
| `.timeline` | `timeline` | Workspace | Weekly Timeline | `calendar` | ⌘2 | `timeline` |
| `.analytics` | `analytics` | Workspace | Analytics | `chart.bar` | ⌘3 | `analytics` |
| `.tags` | `tags` | Workspace | Projects & Tags | `tag` | ⌘4 | `tags` |
| `.schedule` | `schedule` | System | Schedule & Workweek | `clock` | ⌘, | `schedule` |
| `.portability` | `portability` | System | Backup & Export | `square.and.arrow.up` | ⌘E | `data-portability` |

- Raw values are stored (last route), so they never change.
- **⌘, is the app's Settings command** (resolved decision 1). It replaces the standard Settings… item in the Chrono menu and selects `.schedule`. There is no separate Settings window. Settings added later (for example the ⌥Space hotkey) live on that screen.
- Until a module registers its screen, the route shows `EmptyState(symbol:, title:, message: "Not built yet.")`, with accessibility identifier `screen.<raw value>`. Registered screens keep that identifier, so UI tests don't change when a placeholder is replaced.

## Sidebar

Layout from top to bottom, on `surfaceLow`, width min 200 / ideal 224 / max 280 pt:

1. **WORKSPACE** overline (`label`, `textMuted`), then the four Workspace routes.
2. **Slot: sidebar sections.** Zero or more sections from other modules, in registration order. `tags` puts "ACTIVE TAGS" here.
3. **SYSTEM** overline, then the two System routes.
4. Flexible space.
5. **Slot: sidebar footer.** Empty until a module fills it.

Each route row:
- leading: the route's SF Symbol, or the module's **leading indicator** if one is registered (the pulsing recording dot);
- title in `bodyEmphasis`;
- trailing: the module's **badge** if one is registered (the tag count), then the shortcut as a `Keycap`;
- selected: `surfaceContainer` fill, 1 pt `borderSubtle` border, `textPrimary`; unselected: `textSecondary`, `surfaceHigh` at 60% on hover; radius `lg`;
- accessibility: label = title, hint = the shortcut ("Command 1"), trait selected on the current route, identifier `sidebar.<raw value>`.

The sidebar can be hidden with the standard View › Hide Sidebar (⌃⌘S). The selection follows ⌘-shortcuts and menu commands.

## Slots

Other modules fill the shell through one value, built in `App/` (wiring only) and passed to `RootView`. `AnyView` is used only at this boundary.

```swift
/// What other modules plug into the shell. Every field is optional: an empty `ShellContent` is a working shell.
public struct ShellContent {
    public var screens: [ShellRoute: () -> AnyView] = [:]
    public var sidebarSections: [SidebarSection] = []          // between Workspace and System
    public var sidebarFooter: (() -> AnyView)?
    public var leadingIndicators: [ShellRoute: () -> AnyView] = [:]   // replaces the route's symbol
    public var badges: [ShellRoute: () -> AnyView] = [:]               // shown before the route's keycap
    public init() {}
}

public struct SidebarSection: Identifiable {
    public let id: String          // stable, e.g. "tags.active"
    public let title: String       // shown as the overline, e.g. "Active Tags"
    public let content: () -> AnyView
}
```

Each slot view reads what it needs from the environment (`\.stores`, `\.chronoTheme`) and owns its own view model. The shell never looks inside a slot.

## Toolbar

The design's 44 pt title bar becomes a unified window toolbar on `surfaceLow` with a `borderSubtle` bottom divider. The system traffic lights stay.

| Position | Item | Behaviour |
|---|---|---|
| Leading | "Chrono" in `bodyEmphasis` + theme badge | The badge is a `micro` pill tinted with `accentPrimary` (`.tintFill` / `.tintBorder`) reading "Obsidian" or "Tokyo Night Storm". Identifier `toolbar.themeBadge`. |
| Trailing | "New Log" primary button with `Keycap("⌘N")` | Performs `ShellAction.newEntry`. Disabled while nothing handles it. |
| Trailing | Theme toggle, symbol `circle.lefthalf.filled` | Switches to the other theme. Label "Switch theme", identifier `toolbar.themeToggle`. |

The window title stays "Chrono" (accessibility, Window menu and the UI tests rely on it). Not built: the prototype's "Walkthrough Presets" segment and fake traffic lights (interpretation 10).

## Menus and Commands

The menus follow macOS conventions and add the design's commands. Every Chrono command has an accessibility label, and every shortcut is declared with `.keyboardShortcut`, so menus show it.

| Menu | Item | Shortcut | Action |
|---|---|---|---|
| Chrono | Settings… | ⌘, | select `.schedule` (replaces the standard item) |
| File | New Log Entry… | ⌘N | `ShellAction.newEntry` (replaces New Window) |
| Edit | (system standard) | | |
| View | Live Tracker / Weekly Timeline / Analytics | ⌘1 / ⌘2 / ⌘3 | select route |
| View | Projects & Tags | ⌘4 | select `.tags` |
| View | Backup & Export | ⌘E | select `.portability` |
| View | Command Palette… | ⌘K | `ShellAction.openCommandPalette` |
| View | Theme ▸ Obsidian Chrono / Tokyo Night Storm | — | choose theme; the current one is checked |
| View | Show/Hide Sidebar, Enter Full Screen | system | |
| Timer | Start / Pause / Resume (title from the handler) | none, see below | `ShellAction.toggleTimer` |
| Timer | Stop & Commit | ⌘⏎ | `ShellAction.commitTimer` |
| Timer | Add Tag… | ⌥T | `ShellAction.focusTagInput` |
| Window | Chrono (reopens and focuses the main window) | — | open the `main` window |
| Help | (system search only; no help book) | | |

- **No bare-key menu equivalents.** Space is never a menu key equivalent: AppKit checks key equivalents before text fields, so it would stop Space from typing in the focus-item field. The Space shortcut belongs to `tracker` and `menu-bar`, which handle it in their own views when no text field has focus. The Timer item's accessibility hint says "Space".
- Route commands work whenever the main window exists. If the window is closed, they reopen it first, then select the route.
- If startup failed (`StartupErrorView`), every Chrono command is disabled.

### Action registry

```swift
public enum ShellAction: String, CaseIterable, Sendable {
    case newEntry, toggleTimer, commitTimer, focusTagInput, openCommandPalette
}

/// Registered by the module that owns the action. `nil` from `handler(for:)` means the menu item is disabled.
@MainActor
public struct ShellActionHandler {
    public var title: String?            // overrides the menu title, e.g. "Pause" while recording
    public var isEnabled: Bool
    public var perform: () -> Void
}
```

`RootViewModel` keeps one handler per action: `register(_:for:)`, `unregister(_:)`, `handler(for:)`, `perform(_:)`. Registering again replaces the handler. The menus and the New Log button read it, so they update as soon as a module registers or changes its handler.

## Theme and Remembered State

- **Theme:** stored through `SettingsStore` under `SettingKey("appearance.theme")` as a `ThemeID` (JSON string, for example `"tokyoNight"`). It loads in a `.task` when the window appears. Until the load finishes, the window uses Obsidian; the store is in-process, so this is normally within the first frame.
  - Missing key: Obsidian, nothing written.
  - Unreadable value (`.unreadableSetting`) or any other read error: Obsidian, an error logged, and the stored value **left as it is** until the user picks a theme.
  - Choosing a theme applies it at once, then saves it. If the save fails, the theme stays applied for this session and an alert says "Chrono couldn't save the theme" with the error. No silent `try?`.
- **Last route:** `UserDefaults` key `shell.lastRoute` (UI state, allowed by the persistence boundary). `RootViewModel` gets the `UserDefaults` injected, so tests use a throwaway suite. Missing or unknown value: `.tracker`. It is saved on every route change and read once at launch. `UserDefaults` is used instead of `@SceneStorage`, because scene restoration is off when macOS's "Close windows when quitting an application" is on, which is the default.

## Window Behaviour

- One `Window("Chrono", id: "main")` scene, as today. No tabs, no second window.
- Default size 1280 × 820 pt, minimum 900 × 600 pt. macOS remembers the frame.
- **Closing the window doesn't quit** (resolved decision 2). `AppDelegate.applicationShouldTerminateAfterLastWindowClosed` returns `false`; SwiftUI otherwise quits an app whose only scene is a single `Window` when it closes. Chrono keeps its Dock icon (regular activation policy).
- Reopening: clicking the Dock icon, Window › Chrono, or any route command opens the window again on the last route.
- ⌘Q quits as today; the WAL checkpoint in `applicationWillTerminate` stays.

## Code Style (additions)

```swift
// ChronoFeatures/Shell: one table drives the sidebar, the menus and the tests.
public enum ShellRoute: String, CaseIterable, Codable, Sendable, Identifiable {
    case tracker, timeline, analytics, tags, schedule, portability

    public var id: Self { self }

    public var title: String {
        switch self {
        case .tracker: "Live Tracker"
        case .timeline: "Weekly Timeline"
        case .analytics: "Analytics"
        case .tags: "Projects & Tags"
        case .schedule: "Schedule & Workweek"
        case .portability: "Backup & Export"
        }
    }

    /// Every route has one today; optional so a later route can go without. Menus and sidebar keycaps read this.
    public var shortcut: KeyboardShortcut? {
        switch self {
        case .tracker: KeyboardShortcut("1")
        case .timeline: KeyboardShortcut("2")
        case .analytics: KeyboardShortcut("3")
        case .tags: KeyboardShortcut("4")
        case .schedule: KeyboardShortcut(",")
        case .portability: KeyboardShortcut("e")
        }
    }
}
```

- One `RootViewModel` per app, created at wiring time and shared by the window and the `Commands`, so menus and sidebar always agree. It owns the selected route, the theme, the action registry and the save-error state.
- Menu code lives in `ChronoFeatures/Shell/ShellCommands.swift` (a `Commands` type). `ChronoApp` only adds `.commands { ShellCommands(model:) }`.
- Logging: `Logger(subsystem: "local.chrono.Chrono", category: "shell")`. Route changes at `debug`, theme load and save failures at `error`.

## Testing Strategy (additions)

| Level | Location | Covers |
|---|---|---|
| View model | `ChronoFeaturesTests/RootViewModelTests` | Starting route from `UserDefaults` (missing, valid, unknown → `.tracker`); selecting a route saves it; theme load from the fake `SettingsStore` (missing, stored `tokyoNight`, unreadable → Obsidian and the stored value untouched); choosing a theme saves it; a failing save keeps the theme and sets the error state. |
| View model | `ChronoFeaturesTests/ShellActionTests` | Unregistered action: disabled, `perform` does nothing. Registered: enabled, `perform` calls it once, the title override is used. Re-register replaces, unregister disables. `isEnabled: false` keeps the item disabled. |
| Unit | `ChronoFeaturesTests/ShellRouteTests` | Table-driven: every route's title, section, symbol and shortcut match this spec; raw values are unchanged; no route or action uses a shortcut without a modifier; no two commands share a shortcut. |
| Rendering | `ChronoFeaturesTests/ShellRenderingTests` | `RootView` draws off-screen for every route, in both themes, with an empty `ShellContent` and with every slot filled by a stub view. |
| UI smoke | `AppUITests/ShellNavigationTests` | Flow 2: ⌘2, ⌘3, ⌘4, ⌘,, ⌘E and ⌘1 each show `screen.<route>`; clicking `sidebar.tags` shows `screen.tags`. |
| UI smoke | `AppUITests/ShellWindowTests` | Flow 3: the theme toggle changes `toolbar.themeBadge` from "Obsidian" to "Tokyo Night Storm". Flow 4: ⌘W closes the window, the app is still running, Window › Chrono brings it back. |

UI tests launch with `-ChronoInMemoryStore YES -shell.lastRoute tracker -ApplePersistenceIgnoreState YES`, so each flow starts on Live Tracker with its window open, no matter what an earlier run saved or how it ended. An in-memory launch also gets its own `UserDefaults` suite, emptied at every launch, so UI tests never change the real app's remembered route. That makes 4 of the 10 allowed UI flows.

## Boundaries (differences from foundation)

- **Always:**
  - Add routes, shortcuts and actions to the `ShellRoute` / `ShellAction` tables, never as one-off menu items.
  - Plug other modules in through `ShellContent` and the action registry.
  - Give every route screen the identifier `screen.<raw value>`.
- **Ask first:**
  - Adding, removing or renaming a route, or changing a shortcut from the design's map.
  - Adding a second window or a Settings scene.
  - Hiding the Dock icon or changing what closing the window does.
- **Never:**
  - Reference another feature module's types from `Shell/` (slots only).
  - Use a bare key (no modifier) as a menu key equivalent.
  - Quit when the main window closes.
  - Keep anything but window and UI state in `UserDefaults`.

## Success Criteria

1. `make run` opens a window titled "Chrono" with the sidebar from `screen.png`: WORKSPACE (4 routes), SYSTEM (2 routes), Keycap hints ⌘1, ⌘2, ⌘3, ⌘4, ⌘, and ⌘E, and the toolbar with theme badge, New Log (disabled) and theme toggle. Both themes are reviewed against the design. Accepted differences go into Resolved Decisions.
2. Every route shows its screen (a placeholder for now) with identifier `screen.<raw value>`, and its sidebar row is selected.
3. ⌘1, ⌘2, ⌘3, ⌘4, ⌘, and ⌘E switch routes from the keyboard, and the same commands appear with those shortcuts in the Chrono and View menus. UI flow 2 passes.
4. New Log Entry ⌘N, the three Timer items and Command Palette ⌘K appear in their menus and are disabled. A view model test proves they enable and perform once a handler is registered.
5. No menu item uses a key equivalent without a modifier, and no two commands share a shortcut (`ShellRouteTests`).
6. The theme toggle and View › Theme recolour the window at once with no relaunch. After quitting and relaunching `make run`, the chosen theme is back. An unreadable stored theme falls back to Obsidian without overwriting the value (view model test). UI flow 3 passes.
7. After quitting on any route and relaunching, the window opens on that route. A missing or unknown stored value opens Live Tracker.
8. ⌘W closes the window and Chrono keeps running with its Dock icon. Clicking the Dock icon, Window › Chrono or ⌘2 reopens it. UI flow 4 passes.
9. A stub `ShellContent` with a screen, a sidebar section, a footer, a leading indicator and a badge renders each in its place (rendering test), and `Shell/` contains no reference to another feature folder's types.
10. `make check-full` is green: lint, boundaries, unit tests, coverage gate, 4 UI flows and the Release build.

## Out of Scope (Deferred)

- **Command palette UI:** ⌘K only exists as a disabled menu item here (`command-palette`).
- **Toolbar search field:** not in the design; ⌘K covers search.
- **Help book:** the Help menu keeps only the system search.
- **Customisable shortcuts:** only ⌥Space is configurable in V1 (interpretation 9, `menu-bar`).
- **Multiple windows, tabs or detachable screens:** one main window in V1.
- **Menu-bar-only mode (hiding the Dock icon):** decided against for V1 (resolved decision 2).

## Resolved Decisions

1. **⌘, opens Schedule & Workweek in the main window** (2026-12-05). It replaces the standard Settings… item; there is no Settings scene.
2. **Closing the window keeps Chrono running with its Dock icon** (2026-12-05). ⌘Q is the only way to quit.
3. **The window reopens on the last route** (2026-12-05), stored in `UserDefaults`. First launch shows Live Tracker.
4. **Navigation commands live in the View menu** (2026-12-05), with Theme ▸ and Command Palette…. The design's File, Edit, Timer, Window and Help menus are kept; View is added.
5. **Projects & Tags gets ⌘4** (2026-12-05, a departure from the design's shortcut map, which gives it none). The `tags` count badge appears before the keycap instead of replacing it, so the shortcut stays visible.
6. **Window › Chrono is an explicit command** (2026-12-05). SwiftUI lists no Window-menu item for a single `Window` scene, so `ShellCommands` adds one. It stays enabled after a failed startup, because the window then shows why.
7. **The window opens at every launch** (2026-12-05) through `.defaultLaunchBehavior(.presented)` and `.restorationBehavior(.disabled)`; the frame is still remembered. Known limit: if Chrono is killed (not quit) while its window is closed, AppKit can restore that state once and launch with no window. The Dock icon, Window › Chrono and any route shortcut bring it back, and the next clean quit clears it.
8. **Visual review passed** (2026-12-05): you checked both themes against `screen.png`, the Dock reopen and the 1280 × 820 default frame. No further accepted differences beyond those above.

## Open Questions

1. **Who fills the sidebar footer ("Today's Target", 68%, "+38m vs yest.")?** It needs the daily target (`schedule`) and today's logged time (`entries`). Proposal: `schedule` fills it, since it already reads both. This doesn't block `app-shell`, which only provides the slot. Decide in `SPEC-schedule.md`.
