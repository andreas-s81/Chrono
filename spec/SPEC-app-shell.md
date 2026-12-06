# Spec: app-shell — V1

Status: revision 2 implemented (2026-12-05). Revision 1 was implemented on 2026-12-05 (commit `6bf2b5b`).
Module id: `app-shell` (see `spec/capability-map.md`). Depends on: `design-system`.
Inherits tech stack, commands, layout, code style, testing, boundaries and Non-Functional Requirements from `spec/SPEC-foundation.md`. Only differences and additions are listed here.
Visual source of truth: the sidebar, toolbar and window chrome in `spec/stitch_macos_personal_time_tracker/chrono_active_tracker_today/` (Obsidian) and `chrono_active_tracker_today_tokyo_night/` (Tokyo Night); the Preferences section in `chrono_schedule_workweek_settings/` and `chrono_backup_export_data/`; the shortcut map in section 4 of `chrono_full_app_documentation_package.txt`.

## What revision 2 changes

The per-screen designs of 2026-12-05 changed the window chrome, and you chose to follow them. Compared with revision 1:

| Area | Revision 1 (built) | Revision 2 |
|---|---|---|
| Sidebar sections | WORKSPACE (4 routes), slot sections, SYSTEM (2 routes) | WORKSPACE (Timer, Timeline, Analytics), PROJECTS & TAGS (header opens the tags screen, `+` creates a tag, the tag list comes from a slot), PREFERENCES (Settings, Backup & Export) |
| Sidebar header | — | App icon and "Chrono" next to the traffic lights |
| Sidebar titles | Live Tracker, … , Schedule & Workweek | Timer, Timeline, Analytics, Settings, Backup & Export (screen titles keep the long names) |
| Toolbar | "Chrono" + theme badge; New Log button; theme toggle | Today's date; "Quick search or command… ⌘K" field; ⌥Space quick-start hint (slot); theme toggle |
| Slots | `screens`, `sidebarSections`, `sidebarFooter`, `leadingIndicators`, `badges` | `screens`, `projectsList`, `sidebarFooter`, `leadingIndicators`, `quickStartHint` |
| Actions | 5 | + `newTag` (⌘T) |
| Code quality | — | Brought in line with the foundation Non-Functional Requirements (typed identifiers, layout constants, String Catalog) |

Everything not mentioned (routes' raw values, ⌘, as Settings, window behaviour, theme and last-route persistence, the action registry) stays as built.

## Objective

Give Chrono its main window: a themed `NavigationSplitView` with a sidebar that reaches every screen, a toolbar, the app's menus and the in-app keyboard shortcuts. Later modules only plug their screens and sidebar content into it. They never edit the shell to add themselves.

Done looks like this:
- the window shows the sidebar from the design (Workspace, Projects & Tags, Preferences, footer), and every route opens a screen, a placeholder until its module lands;
- ⌘1, ⌘2, ⌘3, ⌘4, ⌘, and ⌘E switch routes, from the keyboard and from the menus;
- the toolbar shows today's date, the ⌘K search field and, once `menu-bar` fills it, the quick-start hint;
- the theme can be switched from the toolbar and the View menu, recolours the window at once, and is remembered across launches;
- closing the window leaves Chrono running, and it can be reopened;
- the actions that belong to later modules (New Log ⌘N, New Tag ⌘T, timer commands, ⌘K, ⌥T) already sit in the menus, disabled until a module handles them.

**In scope:** routes and sidebar, slots for other modules, toolbar, menu commands, the action registry behind them, theme choice and its persistence, the last-route memory, window behaviour (size, close, reopen), placeholder screens, and bringing the shell's code in line with the Non-Functional Requirements.

**Not in scope** (owned elsewhere):
- the content of every screen (`tracker`, `timeline`, `analytics`, `tags`, `schedule`, `data-portability`);
- the tag list under PROJECTS & TAGS and what `+` does (`tags`, through the slot and `ShellAction.newTag`);
- the "Focus Target" footer card (`schedule`, through the footer slot; decided in `capability-map.md`);
- the recording dot on Timer (`tracker`, through the leading-indicator slot);
- the quick-start hint's content and state (`menu-bar`, through the slot);
- the shortcut hint bar at the bottom of the Today screen (`tracker`; it appears on that screen only);
- what the timer, New Log, New Tag, ⌘K and ⌥T actions do (`tracker`, `tags`, `command-palette`);
- the global ⌥Space hotkey and the `MenuBarExtra` (`menu-bar`).

## Routes

One enum is the single table of screens. The sidebar, the View menu, the shortcut hints and the tests all read from it.

| Route (`ShellRoute`) | Raw value | Sidebar group | Sidebar title | Screen title | Symbol | Shortcut | Filled by |
|---|---|---|---|---|---|---|---|
| `.tracker` | `tracker` | Workspace | Timer | Live Tracker | `timer` | ⌘1 | `tracker` |
| `.timeline` | `timeline` | Workspace | Timeline | Weekly Timeline | `calendar.day.timeline.left` | ⌘2 | `timeline` |
| `.analytics` | `analytics` | Workspace | Analytics | Analytics | `chart.line.uptrend.xyaxis` | ⌘3 | `analytics` |
| `.tags` | `tags` | Projects & Tags (header) | Projects & Tags | Projects & Tags | `tag` | ⌘4 | `tags` |
| `.schedule` | `schedule` | Preferences | Settings | Schedule & Workweek | `slider.horizontal.3` | ⌘, | `schedule` |
| `.portability` | `portability` | Preferences | Backup & Export | Backup & Export | `externaldrive` | ⌘E | `data-portability` |

- Raw values are stored (last route), so they never change.
- **⌘, is the app's Settings command** (resolved decision 1). It replaces the standard Settings… item in the Chrono menu and selects `.schedule`. There is no Settings scene.
- The screen title is what the window's navigation title, the View menu and VoiceOver use; the sidebar title is the short label from the design.
- Until a module registers its screen, the route shows `EmptyState(symbol:, title:, message:)` with the "Not built yet." message from the String Catalog, and accessibility identifier `screen.<raw value>`. Registered screens keep that identifier, so UI tests don't change when a placeholder is replaced.

## Sidebar

Layout from top to bottom, on `surfaceLow`, width min 200 / ideal 224 / max 280 pt (named in `SidebarLayout`):

1. **Header:** the app icon (`ChronoDesign` asset, 20 pt) and "Chrono" in `bodyEmphasis`, in the title-bar row beside the traffic lights.
2. **WORKSPACE** overline (`label`, `textMuted`), then Timer, Timeline and Analytics.
3. **PROJECTS & TAGS** header row: the overline is a button that selects `.tags` (identifier `sidebar.tags`; it shows the selected style while `.tags` is the route), with a trailing `+` icon button that performs `ShellAction.newTag` (label "New Tag", identifier `sidebar.newTag`, disabled while nothing handles it). Below it, the **projects list slot**, empty until `tags` fills it with tag rows (colour dot, name, hours this week).
4. **PREFERENCES** overline, then Settings and Backup & Export.
5. Flexible space.
6. **Footer slot.** Empty until `schedule` fills it with the "Focus Target 6h 40m / 8h" card.

Each route row:
- leading: the route's SF Symbol, or the module's **leading indicator** if one is registered (the pulsing recording dot);
- sidebar title in `bodyEmphasis`;
- trailing: the shortcut as a `Keycap`;
- selected: `surfaceContainer` fill, 1 pt `borderSubtle` border, `textPrimary`; unselected: `textSecondary`, `surfaceHigh` at `Opacity.hover` on hover; radius `lg`;
- accessibility: label = screen title, hint = the shortcut ("Command 1"), trait selected on the current route, identifier `sidebar.<raw value>`.

The sidebar can be hidden with the standard View › Hide Sidebar (⌃⌘S). The selection follows ⌘-shortcuts and menu commands.

## Slots

Other modules fill the shell through one value, built in `App/` (wiring only) and passed to `RootView`. `AnyView` is used only at this boundary (foundation AR8).

```swift
/// What other modules plug into the shell. Every field is optional: an empty `ShellContent` is a working shell.
public struct ShellContent {
    public var screens: [ShellRoute: () -> AnyView] = [:]
    public var projectsList: (() -> AnyView)?                         // under the PROJECTS & TAGS header (tags)
    public var sidebarFooter: (() -> AnyView)?                        // Focus Target card (schedule)
    public var leadingIndicators: [ShellRoute: () -> AnyView] = [:]   // replaces the route's symbol (tracker)
    public var quickStartHint: (() -> AnyView)?                       // toolbar ⌥Space hint (menu-bar)
    public var sheet: ShellSheet?                                     // one sheet over the window (command-palette)
    public init() {}
}
```

`ShellSheet` (added by `command-palette`, 2026-12-06) carries four closures: `isPresented() -> Bool`, `setPresented(Bool)`, `onDismiss()` and `content() -> AnyView`. `RootView` presents it with `.sheet(isPresented:onDismiss:)`; the shell knows nothing else about it. It is `nil` unless a module supplies it.

Revision 1's generic `sidebarSections` and the `badges` slot are removed: the design has one fixed tag section and no route badges, and an unused extension point is speculative (foundation CC9).

Each slot view reads what it needs from the environment (`\.stores`, `\.chronoTheme`) and owns its own view model. The shell never looks inside a slot.

## Toolbar

A unified window toolbar on `surfaceBase` with a `borderSubtle` bottom divider. The system traffic lights stay.

| Position | Item | Behaviour |
|---|---|---|
| Leading | Today's date: `calendar` symbol + "Today, Oct 24" | Formatted with `Date.FormatStyle` from the injected `TimeSource` and `Calendar`; a `TimelineView(.everyMinute)` refreshes it, so it changes at midnight. Not interactive. Identifier `toolbar.date`. |
| Leading | Search field: magnifier, "Quick search or command…", `Keycap("⌘K")` | A button styled as a recessed input well (not a text field; the palette owns text input). Performs `ShellAction.openCommandPalette`; disabled while nothing handles it. Label "Search", identifier `toolbar.search`. |
| Trailing | Quick-start hint slot | Whatever `menu-bar` registers (a pill with a state dot, `Keycap("⌥Space")` and "quick start"). Nothing is shown while the slot is empty. |
| Trailing | Theme toggle, symbol `circle.lefthalf.filled` | Switches to the next theme, in the order Obsidian, Tokyo Night, Catppuccin, then back to Obsidian *(revision 4)*. Label "Switch theme", accessibility value = the current theme's name, identifier `toolbar.themeToggle`. It takes the place of the design's avatar (no accounts). |

The window title stays "Chrono" (Window menu, accessibility and UI tests rely on it); the toolbar hides it visually. Not built: the avatar, the "Walkthrough Presets" segment and fake traffic lights (capability-map interpretation 10). Removed from revision 1: the theme badge and the New Log button (the design has neither; New Log stays in the File menu and the tracker's hint bar).

## Menus and Commands

The menus follow macOS conventions and add the design's commands. Every Chrono command has an accessibility label, and every shortcut is declared with `.keyboardShortcut`, so menus show it.

| Menu | Item | Shortcut | Action |
|---|---|---|---|
| Chrono | Settings… | ⌘, | select `.schedule` (replaces the standard item) |
| File | New Log Entry… | ⌘N | `ShellAction.newEntry` (replaces New Window) |
| File | New Tag… | ⌘T | `ShellAction.newTag` |
| Edit | (system standard) | | |
| View | Live Tracker / Weekly Timeline / Analytics | ⌘1 / ⌘2 / ⌘3 | select route |
| View | Projects & Tags | ⌘4 | select `.tags` |
| View | Backup & Export | ⌘E | select `.portability` |
| View | Command Palette… | ⌘K | `ShellAction.openCommandPalette` |
| View | Theme ▸ Obsidian Chrono / Tokyo Night Storm / Catppuccin Mocha | — | choose theme; the current one is checked |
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
    case newEntry, newTag, toggleTimer, commitTimer, focusTagInput, openCommandPalette
}

/// Registered by the module that owns the action. `nil` from `handler(for:)` means the menu item is disabled.
@MainActor
public struct ShellActionHandler {
    public var title: String?   // overrides the menu title, e.g. "Pause" while recording
    public var isEnabled: Bool
    public var perform: () -> Void
}
```

`RootViewModel` keeps one handler per action: `register(_:for:)`, `unregister(_:)`, `handler(for:)`, `perform(_:)`. Registering again replaces the handler. The menus, the sidebar `+` and the toolbar search field read it, so they update as soon as a module registers or changes its handler.

**Changed 2026-12-06 by `tracker` (written without your review):** a menu item whose action shows something in the main window opens that window first, so ⌘N or ⌘↩ with the window closed does not act out of sight. Every action does (`ShellAction.showsWindow`) except `toggleTimer`.

## Theme and Remembered State

- **Theme:** stored through `SettingsStore` under `SettingKey.appearanceTheme` (`"appearance.theme"`) as an `AppearanceTheme` (JSON string, for example `"tokyoNight"`). *Revision 3, 2026-12-06:* `AppearanceTheme` is ChronoCore's enum of the user's choice, with the same raw values as design-system's `ThemeID`, so stored values carry over. `RootViewModel` holds an `AppearanceTheme` and doesn't import ChronoDesign (NFR AR2); the views map it to a `ChronoTheme` with exhaustive switches both ways, so a theme added on one side only doesn't compile. It loads in a `.task` when the window appears. Until the load finishes, the window uses Obsidian; the store is in-process, so this is normally within the first frame.
  - Missing key: Obsidian, nothing written.
  - Unreadable value (`.unreadableSetting`) or any other read error: Obsidian, an error logged, and the stored value **left as it is** until the user picks a theme.
  - Choosing a theme applies it at once, then saves it. If the save fails, the theme stays applied for this session and an alert says "Chrono couldn't save the theme" with the error. No silent `try?`.
- **Last route:** `UserDefaults` key `DefaultsKey.lastRoute` (`"shell.lastRoute"`; UI state, allowed by the persistence boundary). `RootViewModel` gets the `UserDefaults` injected, so tests use a throwaway suite. Missing or unknown value: `.tracker`. It is saved on every route change and read once at launch. `UserDefaults` is used instead of `@SceneStorage`, because scene restoration is off when macOS's "Close windows when quitting an application" is on, which is the default.

## Window Behaviour

- One `Window("Chrono", id: "main")` scene, as today. No tabs, no second window. The `MenuBarExtra` scene added by `menu-bar` sits beside it in `ChronoApp`.
- Default size 1280 × 820 pt, minimum 900 × 600 pt (named in `WindowLayout`). macOS remembers the frame.
- **Closing the window doesn't quit** (resolved decision 2). `AppDelegate.applicationShouldTerminateAfterLastWindowClosed` returns `false`. Chrono keeps its Dock icon (regular activation policy).
- Reopening: clicking the Dock icon, Window › Chrono, or any route command opens the window again on the last route.
- ⌘Q quits as today; the WAL checkpoint in `applicationWillTerminate` stays.

## Code Style (additions)

The shell is the first module held to the foundation Non-Functional Requirements, so its code shows the pattern the others follow.

```swift
// ChronoFeatures/Shell: one table drives the sidebar, the menus and the tests.
public enum ShellRoute: String, CaseIterable, Codable, Sendable, Identifiable {
    case tracker, timeline, analytics, tags, schedule, portability

    public var id: Self { self }

    /// Long title: placeholder screen, View menu, VoiceOver. Looked up in the String Catalog (MN5).
    public var screenTitle: String {
        switch self {
        case .tracker: ShellStrings.liveTracker
        case .timeline: ShellStrings.weeklyTimeline
        case .analytics: ShellStrings.analytics
        case .tags: ShellStrings.projectsAndTags
        case .schedule: ShellStrings.scheduleAndWorkweek
        case .portability: ShellStrings.backupAndExport
        }
    }

    public var sidebarGroup: SidebarGroup {
        switch self {
        case .tracker, .timeline, .analytics: .workspace
        case .tags: .projects
        case .schedule, .portability: .preferences
        }
    }
}

/// Typed identifiers, declared once (MN4). The UI tests spell the same strings; a unit test pins them.
public enum ShellAccessibilityID {
    public static func screen(_ route: ShellRoute) -> String { "screen.\(route.rawValue)" }
    public static func sidebarRow(_ route: ShellRoute) -> String { "sidebar.\(route.rawValue)" }
    public static let newTag = "sidebar.newTag"
    public static let search = "toolbar.search"
    public static let date = "toolbar.date"
    public static let themeToggle = "toolbar.themeToggle"
}

/// Sizes that belong to the sidebar only (MN1). Shared sizes are tokens in ChronoDesign.
public enum SidebarLayout {
    public static let minWidth: CGFloat = 200
    public static let idealWidth: CGFloat = 224
    public static let maxWidth: CGFloat = 280
    public static let appIconSize: CGFloat = 20
}
```

- One `RootViewModel` per app, created at wiring time and shared by the window and the `Commands`, so menus and sidebar always agree. It owns the selected route, the theme, the action registry and the save-error state. It imports no SwiftUI (foundation AR2). `ShellRoute.shortcut` returns a `KeyboardShortcut`, so `ShellRoute.swift` imports SwiftUI; the view model only reads routes.
- Menu code lives in `ChronoFeatures/Shell/ShellCommands.swift` (a `Commands` type), built from the item views in `ShellMenuItems.swift` (`RouteMenuItem`, `ActionMenuItem`, `ThemeMenuPicker`) so a unit test can draw them. `ChronoApp` only adds `.commands { ShellCommands(model:) }`.
- User-facing strings live in `ChronoFeatures/Resources/Localizable.xcstrings`, read through `ShellStrings` (`String(localized:bundle: .module)`); `Package.swift` sets `defaultLocalization: "en"`. Two keys differ from others only by "…" ("New Tag…", "Settings…"), so they set `generatesSymbol: false`; `ShellStringsTests` checks that the catalog and `ShellStrings` list the same keys.
- Views read "now" from `@Environment(\.timeSource)`, which `App/` sets to the stores' `SystemTimeSource`. The toolbar date is `TodayTitle.text(for:calendar:locale:)` inside `TimelineView(.everyMinute)`.
- Logging: `LogCategory.shell.logger`. Route changes at `debug`, theme load and save failures at `error`.

## Testing Strategy (additions)

| Level | Location | Covers |
|---|---|---|
| View model | `ChronoFeaturesTests/RootViewModelTests` | Starting route from `UserDefaults` (missing, valid, unknown → `.tracker`); selecting a route saves it; theme load from the fake `SettingsStore` (missing, stored `tokyoNight` or `catppuccin`, unreadable → Obsidian and the stored value untouched); choosing a theme saves it; the toggle steps through every theme and wraps; a failing save keeps the theme and sets the error state. |
| View model | `ChronoFeaturesTests/ShellActionTests` | For all 6 actions: unregistered → disabled and `perform` does nothing; registered → enabled, `perform` calls it once, the title override is used. Re-register replaces, unregister disables. `isEnabled: false` keeps the item disabled. |
| Unit | `ChronoFeaturesTests/ShellRouteTests` | Table-driven: every route's sidebar title, screen title, group, symbol and shortcut match this spec; raw values are unchanged; no route or action uses a shortcut without a modifier; no two commands share a shortcut (⌘T included). |
| Unit | `ChronoFeaturesTests/ToolbarDateTests` | The date label for a fixed `TimeSource` and `Calendar` (`en_US_POSIX`, fixed time zone) reads "Today, Oct 24"; one minute after midnight it shows the next day. |
| Rendering | `ChronoFeaturesTests/ShellRenderingTests` | `RootView` draws off-screen for every route, in every theme, with an empty `ShellContent` and with every slot (projects list, footer, leading indicator, quick-start hint) filled by a stub view. |
| UI smoke | `AppUITests/ShellNavigationTests` | Flow 2: ⌘2, ⌘3, ⌘4, ⌘,, ⌘E and ⌘1 each show `screen.<route>`; clicking `sidebar.tags` (the section header) shows `screen.tags`; `sidebar.newTag` and `toolbar.search` exist and are disabled. |
| UI smoke | `AppUITests/ShellWindowTests` | Flow 3: the theme toggle changes `toolbar.themeToggle`'s value from "Obsidian Chrono" to "Tokyo Night Storm" (the next theme). Flow 4: ⌘W closes the window, the app is still running, Window › Chrono brings it back. |

UI tests launch with `-ChronoInMemoryStore YES -shell.lastRoute tracker -ApplePersistenceIgnoreState YES`, so each flow starts on Live Tracker with its window open, no matter what an earlier run saved or how it ended. An in-memory launch also gets its own `UserDefaults` suite, emptied at every launch, so UI tests never change the real app's remembered route. That stays at 4 of the 10 allowed UI flows.

## Boundaries (differences from foundation)

- **Always:**
  - Add routes, shortcuts and actions to the `ShellRoute` / `ShellAction` tables, never as one-off menu items.
  - Plug other modules in through `ShellContent` and the action registry.
  - Give every route screen the identifier `ShellAccessibilityID.screen(route)`.
- **Ask first:**
  - Adding, removing or renaming a route, or changing a shortcut from the design's map.
  - Adding a second window or a Settings scene.
  - Hiding the Dock icon or changing what closing the window does.
  - Adding a slot (each one is API every module can depend on).
- **Never:**
  - Reference another feature module's types from `Shell/` (slots only).
  - Use a bare key (no modifier) as a menu key equivalent.
  - Quit when the main window closes.
  - Keep anything but window and UI state in `UserDefaults`.

## Success Criteria

1. `make run` opens a window titled "Chrono" with the sidebar from `chrono_active_tracker_today/screen.png`: header with icon and name; WORKSPACE (Timer ⌘1, Timeline ⌘2, Analytics ⌘3); PROJECTS & TAGS header with `+`; PREFERENCES (Settings ⌘,, Backup & Export ⌘E); and the toolbar with today's date, the ⌘K search field (disabled) and the theme toggle. Both themes are reviewed against the design; accepted differences go into Resolved Decisions.
2. Every route shows its screen (a placeholder for now) with identifier `screen.<raw value>`, and its sidebar row or header is selected.
3. ⌘1, ⌘2, ⌘3, ⌘4, ⌘, and ⌘E switch routes from the keyboard, and the same commands appear with those shortcuts in the Chrono and View menus. UI flow 2 passes.
4. New Log Entry ⌘N, New Tag ⌘T, the three Timer items and Command Palette ⌘K appear in their menus and are disabled, as are the sidebar `+` and the toolbar search field. A view model test proves they enable and perform once a handler is registered.
5. No menu item uses a key equivalent without a modifier, and no two commands share a shortcut (`ShellRouteTests`).
6. The theme toggle and View › Theme recolour the window at once with no relaunch. After quitting and relaunching `make run`, the chosen theme is back. An unreadable stored theme falls back to Obsidian without overwriting the value (view model test). UI flow 3 passes.
7. After quitting on any route and relaunching, the window opens on that route. A missing or unknown stored value opens Live Tracker.
8. ⌘W closes the window and Chrono keeps running with its Dock icon. Clicking the Dock icon, Window › Chrono or ⌘2 reopens it. UI flow 4 passes.
9. A stub `ShellContent` with a screen, a projects list, a footer, a leading indicator and a quick-start hint renders each in its place (rendering test), and `Shell/` contains no reference to another feature folder's types.
10. **Non-Functional Requirements:** `Shell/` and `App/` contain no inline accessibility identifiers, `UserDefaults` keys, SF Symbol names, log subsystem strings or layout numbers outside named constants; no user-facing string outside the String Catalog; no SwiftUI import in `RootViewModel.swift`.
11. `make check-full` is green: lint, boundaries, unit tests, coverage gate, 4 UI flows and the Release build.

## Out of Scope (Deferred)

- **Command palette UI:** ⌘K and the toolbar field only perform a disabled action here (`command-palette`).
- **Help book:** the Help menu keeps only the system search.
- **Customisable shortcuts:** only ⌥Space is configurable in V1 (interpretation 9, `menu-bar`).
- **Multiple windows, tabs or detachable screens:** one main window in V1.
- **Menu-bar-only mode (hiding the Dock icon):** decided against for V1 (resolved decision 2).
- **Avatar and accounts:** not built (capability-map interpretation 10).

## Resolved Decisions

1. **⌘, opens Schedule & Workweek in the main window** (2026-12-05). It replaces the standard Settings… item; there is no Settings scene. The "Golden Gate" documents' Settings scene is not adopted (capability-map interpretation 12).
2. **Closing the window keeps Chrono running with its Dock icon** (2026-12-05). ⌘Q is the only way to quit.
3. **The window reopens on the last route** (2026-12-05), stored in `UserDefaults`. First launch shows Live Tracker.
4. **Navigation commands live in the View menu** (2026-12-05), with Theme ▸ and Command Palette…. The design's File, Edit, Timer, Window and Help menus are kept; View is added.
5. **Projects & Tags keeps ⌘4** (2026-12-05, a departure from the design's shortcut map, which gives it none). In revision 2 it is reached by the section header, which shows no keycap; ⌘4 lives in the View menu.
6. **Window › Chrono is an explicit command** (2026-12-05). SwiftUI lists no Window-menu item for a single `Window` scene, so `ShellCommands` adds one. It stays enabled after a failed startup, because the window then shows why.
7. **The window opens at every launch** (2026-12-05) through `.defaultLaunchBehavior(.presented)` and `.restorationBehavior(.disabled)`; the frame is still remembered. Known limit: if Chrono is killed (not quit) while its window is closed, AppKit can restore that state once and launch with no window. The Dock icon, Window › Chrono and any route shortcut bring it back, and the next clean quit clears it.
8. **Revision 1 visual review passed** (2026-12-05) against the walkthrough prototype. Revision 2 needs its own review (criterion 1).
9. **Follow the per-screen chrome** (2026-12-05, revision 2): sidebar groups, short sidebar titles, toolbar date and search field, as listed in "What revision 2 changes".
10. **The theme toggle stays in the toolbar** (2026-12-05) in the avatar's place, because the design has no other visible way to switch themes. The theme badge goes.
11. **The footer card belongs to `schedule`** (2026-12-05), closing revision 1's open question; `tracker` supplies nothing to it.
12. **New Tag is ⌘T** (2026-12-05), from the tags screen's "Create Tag ⌘T". The design's per-tag "Start ⌘1…⌘5" shortcuts are not built: they clash with the route shortcuts.
