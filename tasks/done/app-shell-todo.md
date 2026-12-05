# Tasks: app-shell

Source: `tasks/plan.md`, `spec/SPEC-app-shell.md`. Each task ends with `make check-fast` green after edits and `make check-task` green when it's done. Paths are relative to `Packages/ChronoKit/Sources/ChronoFeatures/Shell/` unless they start with `App/`, `AppUITests/` or `Tests/`.

---

## Task 1: Routes, sidebar and placeholder screens

**Description:**
- Add `ShellRoute` (spec table): raw values, `title`, `symbol`, `section` (`.workspace` / `.system`), and `shortcut: KeyboardShortcut?`.
- `RootViewModel` gains `selectedRoute: ShellRoute` (starts at `.tracker`) and `select(_:)`. It keeps its no-argument init in this task.
- `SidebarView` lays out the WORKSPACE overline, its four routes, the SYSTEM overline, its two routes, then flexible space. Rows are custom `Button`s (plan → Architecture Decisions):
  - symbol, title, and a `Keycap` when the route has a shortcut;
  - selected and hover styling from tokens;
  - accessibility label = title, hint = the spoken shortcut, `.isSelected` on the current row, identifier `sidebar.<raw>`.
- The detail column shows `EmptyState(symbol:, title:, message: "Not built yet.")` with identifier `screen.<raw>`.
- Sidebar width: min 200 / ideal 224 / max 280.

**Acceptance criteria:**
- [x] `ShellRouteTests`, table-driven from the spec: titles, symbols, sections, shortcuts (⌘1, ⌘2, ⌘3, ⌘4 since resolved decision 5, ⌘, and ⌘E) and raw values. The routes appear in spec order.
- [x] `RootViewModelTests`: the model starts on `.tracker`, and `select(.analytics)` changes `selectedRoute`.
- [x] `ShellRenderingTests` draws `RootView` once per route in both themes (12 draws) without failing.

**Verification:** `swift test --package-path Packages/ChronoKit --filter ChronoFeaturesTests`; `make check-task`; `make run` and click through all six rows
**Dependencies:** None
**Files likely touched:** `ShellRoute.swift` (new), `SidebarView.swift` (new), `RootView.swift`, `RootViewModel.swift`, `Tests/ChronoFeaturesTests/{ShellRouteTests,RootViewModelTests,ShellRenderingTests}.swift`
**Estimated scope:** M

---

## Task 2: Navigation menus and shortcuts, with the model shared by window and menus

**Description:**
- `ShellCommands: Commands` takes the model and adds:
  - `CommandGroup(replacing: .appSettings)`: "Settings…" ⌘, selects `.schedule`;
  - a View-menu group (`CommandGroup(before: .sidebar)`) with one button per route except `.schedule`, using each route's `shortcut`, plus a divider.
- `AppDelegate` builds the `RootViewModel` when `Startup` is `.ready`. `ChronoApp` passes it to `RootView` and adds `.commands { ShellCommands(model:) }`.
- Check the running menu bar for a ⌘E clash with Edit › Find (plan → Risks). Fix it if there is one.
- Add `AppUITests/ShellNavigationTests` (flow 2): ⌘2, ⌘3, ⌘4, ⌘,, ⌘E and ⌘1 each show `screen.<raw>`, and clicking `sidebar.analytics` shows `screen.analytics`.

**Acceptance criteria:**
- [x] In `make run`, the View menu lists Live Tracker ⌘1, Weekly Timeline ⌘2, Analytics ⌘3, Projects & Tags ⌘4 and Backup & Export ⌘E. The Chrono menu shows Settings… ⌘,. Each item selects its route, and the sidebar selection follows.
- [x] ⌘E selects Backup & Export with nothing else bound to it in the menu bar.
- [x] UI flow 2 passes, and the launch flow is still green.

**Found (2026-12-05, menu probe in a throwaway UI test):** no Edit › Find submenu, so ⌘E is unambiguous. The probe also showed View had no sidebar toggle and Help offered an empty "Chrono Help". `SidebarCommands()` and `CommandGroup(replacing: .help) {}` fix both. There is no File menu until Task 6 gives it an item. `ChronoFeatures` coverage is 88.0%, because `ShellCommands` only runs in the app and is covered by UI flow 2.

**Verification:** `make check-task` (warn first: new UI flows may trigger the Accessibility prompt); `make run` and walk the menus
**Dependencies:** Task 1
**Files likely touched:** `ShellCommands.swift` (new), `App/ChronoApp.swift`, `App/AppDelegate.swift`, `AppUITests/ShellNavigationTests.swift` (new)
**Estimated scope:** M

---

## Task 3: Reopen on the last route

**Description:**
- `RootViewModel.init(defaults: UserDefaults)` reads `shell.lastRoute` once, and `.tracker` when it is missing or unknown. Every change of `selectedRoute` writes the raw value back.
- Wire `UserDefaults.standard` in `App/`. Update the preview and the rendering tests.
- Every UI test launches with `-ChronoInMemoryStore YES -shell.lastRoute tracker`, through one shared launch helper.

**Acceptance criteria:**
- [x] `RootViewModelTests`, each with a throwaway suite: missing → `.tracker`, `"analytics"` → `.analytics`, `"bogus"` → `.tracker`; `select(.timeline)` stores `"timeline"`.
- [x] `make run`: quit on Analytics, relaunch, and the window opens on Analytics (criterion 7). (Your check, 2026-12-05.)
- [x] UI flows 1–2 stay green no matter which route the last manual run ended on.

**Added:** an in-memory launch (UI tests) uses its own `UserDefaults` suite, emptied at every launch (`App/Startup.swift`). Without it, UI tests would change the real app's remembered route.

**Verification:** `make check-task`; manual relaunch check (your Checkpoint A)
**Dependencies:** Task 2
**Files likely touched:** `RootViewModel.swift`, `RootView.swift` (preview), `App/AppDelegate.swift`, `AppUITests/{LaunchSmokeTests,ShellNavigationTests}.swift` (+ a small `AppLaunch.swift` helper), `Tests/ChronoFeaturesTests/RootViewModelTests.swift`
**Estimated scope:** M

---

## Task 4: Theme choice saved and loaded

**Description:**
- `RootViewModel.init(settings: any SettingsStore, defaults:)` adds:
  - `load() async`, which reads `SettingKey("appearance.theme")` as `ThemeID`:
    - missing → Obsidian, nothing written;
    - an error → Obsidian, an error logged (category `shell`), the stored value left untouched;
  - `choose(_ id: ThemeID) async`, which sets `theme` first, then saves. On failure it sets `saveError` (a message with the error) and keeps the theme.
  - `toggleTheme() async`, which switches to the other theme.
- `RootView` calls `.task { await model.load() }`. Update the wiring in `App/` (`stores.settings`).
- Add a test-only `FailingSettingsStore` in `ChronoFeaturesTests` for the read and write failures.

**Acceptance criteria:**
- [x] `RootViewModelTests`:
  - stored `tokyoNight` → `load()` gives `.tokyoNight`;
  - missing key → `.obsidian`, and the key is still missing afterwards;
  - stored `"purple"` (unreadable) → `.obsidian`, and the raw stored JSON is unchanged.
- [x] `choose(.tokyoNight)` stores `"tokyoNight"`. With a failing store, `theme == .tokyoNight` and `saveError != nil`.
- [x] `toggleTheme()` goes Obsidian → Tokyo Night → Obsidian.

**Verification:** `swift test --package-path Packages/ChronoKit --filter RootViewModelTests`; `make check-task`
**Dependencies:** Task 3
**Files likely touched:** `RootViewModel.swift`, `RootView.swift`, `App/AppDelegate.swift`, `Tests/ChronoFeaturesTests/{RootViewModelTests,FailingSettingsStore}.swift`
**Estimated scope:** M

---

## Task 5: Theme toolbar, View › Theme and the save-error alert

**Description:**
- `ShellToolbar` uses a unified window toolbar on `surfaceLow`. It holds:
  - leading: "Chrono" (`bodyEmphasis`) and the theme badge, a `micro` pill tinted with `accentPrimary` reading "Obsidian" or "Tokyo Night Storm", identifier `toolbar.themeBadge`;
  - trailing: the theme toggle (`circle.lefthalf.filled`, label "Switch theme", identifier `toolbar.themeToggle`).
- Add View › Theme ▸ to `ShellCommands` with both themes, the current one checked (a `Picker` in the menu).
- `RootView` shows `.alert("Chrono couldn't save the theme", …)` bound to `saveError`.
- Add `AppUITests/ShellWindowTests` flow 3: clicking the toggle changes the badge from "Obsidian" to "Tokyo Night Storm".

**Acceptance criteria:**
- [x] `make run`: the toggle and View › Theme both recolour the whole window at once. After a relaunch the chosen theme is back (criterion 6).
- [x] The badge text is a pure function of `ThemeID`, unit-tested for both themes.
- [x] UI flow 3 passes, flows 1–2 stay green, and `ShellRenderingTests` still draws everything in both themes.

**Added:** a rendering test that builds `RootView` in an off-screen `NSWindow`, so the toolbar is created and drawn. It checks that the toolbar has items and the window title stays "Chrono". `ChronoFeatures` coverage is 84.0%; nearly all the uncovered lines are `ShellCommands.swift` (2/79), which runs only in the app and is covered by UI flows 2–3. The other shell files are at 95–100%.

**Verification:** `make check-task`; `make run` in both themes
**Dependencies:** Task 4
**Files likely touched:** `ShellToolbar.swift` (new), `ShellCommands.swift`, `RootView.swift`, `AppUITests/ShellWindowTests.swift` (new), `Tests/ChronoFeaturesTests/ShellRouteTests.swift` (badge text)
**Estimated scope:** M

---

## Task 6: Action registry and the disabled action menus

**Description:**
- Add `ShellAction` (`newEntry`, `toggleTimer`, `commitTimer`, `focusTagInput`, `openCommandPalette`) with a `shortcut` and a default title for each:
  - New Log Entry… ⌘N;
  - Start Timer (no key equivalent; accessibility hint "Space");
  - Stop & Commit ⌘⏎;
  - Add Tag… ⌥T;
  - Command Palette… ⌘K.
- Add `ShellActionHandler` (`title`, `isEnabled`, `perform`).
- Add `register(_:for:)`, `unregister(_:)`, `handler(for:)`, `isEnabled(_:)`, `title(for:)` and `perform(_:)` to `RootViewModel`.
- Menus:
  - File: New Log Entry… replaces `.newItem`;
  - a new Timer menu (`CommandMenu("Timer")`) with its three items;
  - View: Command Palette….
- Toolbar: add the "New Log" primary button with `Keycap("⌘N")`, disabled unless `isEnabled(.newEntry)`.

**Acceptance criteria:**
- [x] `ShellActionTests`:
  - unregistered → disabled, and `perform` does nothing;
  - registered → enabled, `perform` calls the handler once, and `title` uses the override;
  - re-registering replaces the handler, and `unregister` disables the action again;
  - `isEnabled: false` keeps it disabled.
- [x] `ShellRouteTests` (criterion 5): across all routes, actions and Settings, no shortcut lacks a modifier and none is used twice.
- [x] `make run`: ⌘N, the Timer items and ⌘K appear with their shortcuts, all disabled. The New Log button is disabled (criterion 4).

**Checked (2026-12-05, menu probe):** the menu bar reads Chrono, File, Edit, View, Timer, Window, Help. New Log Entry…, Command Palette…, the three Timer items and the toolbar's New Log button exist and are disabled. The route and theme items are enabled.

**Verification:** `swift test --package-path Packages/ChronoKit --filter 'ShellActionTests|ShellRouteTests'`; `make check-task`; `make run` and check the menus
**Dependencies:** Task 5
**Files likely touched:** `ShellAction.swift` (new), `RootViewModel.swift`, `ShellCommands.swift`, `ShellToolbar.swift`, `Tests/ChronoFeaturesTests/{ShellActionTests,ShellRouteTests}.swift`
**Estimated scope:** M

---

## Task 7: `ShellContent` slots

**Description:**
- Add `ShellContent` and `SidebarSection` as in the spec.
- `RootView(model:content:)` defaults `content` to `ShellContent()`, and uses each slot in place of its default:
  - `screens[route]` instead of the placeholder;
  - `sidebarSections` between Workspace and System, each under its overline;
  - `sidebarFooter` at the bottom;
  - `leadingIndicators[route]` instead of the symbol;
  - `badges[route]` before the keycap (resolved decision 5).
- A registered screen is wrapped so it keeps the `screen.<raw>` identifier.
- `App/` passes `ShellContent()`.

**Acceptance criteria:**
- [x] `ShellRenderingTests` draws a fully stubbed `ShellContent` (one screen, two sections, a footer, an indicator and a badge) in both themes. A pure layout-model test checks the sidebar order: Workspace, the sections in registration order, System, then the footer.
- [x] With an empty `ShellContent`, the rendering is unchanged from Task 5 (same routes, same placeholders).
- [x] `grep` shows `Shell/` refers to no type from another feature folder (criterion 9).

**Verification:** `swift test --package-path Packages/ChronoKit --filter ShellRenderingTests`; `make check-task`
**Dependencies:** Task 1 (and Task 6, because both edit `RootView`)
**Files likely touched:** `ShellContent.swift` (new), `RootView.swift`, `SidebarView.swift`, `App/ChronoApp.swift`, `Tests/ChronoFeaturesTests/ShellRenderingTests.swift`
**Estimated scope:** M

---

## Task 8: Closing keeps Chrono running; reopening the window

**Description:**
- `AppDelegate.applicationShouldTerminateAfterLastWindowClosed` returns `false`.
- Add `.defaultSize(width: 1280, height: 820)` to the `Window` scene and a 900×600 minimum frame on the root, with `.windowResizability(.contentMinSize)`.
- Route commands and Settings… call `openWindow(id: "main")` before selecting.
- If the Dock click doesn't reopen the window, add `applicationShouldHandleReopen` (plan → Risks).
- When `Startup` failed, `ShellCommands` gets no model and every Chrono command is disabled.
- Add flow 4 to `ShellWindowTests`: ⌘W closes the window, the app is still running, and Window › Chrono brings it back.

**Acceptance criteria:**
- [x] `make run`: ⌘W leaves Chrono running in the Dock. The Dock icon, Window › Chrono and ⌘2 each reopen the window, on the last route (⌘2 on Weekly Timeline). ⌘Q quits, and the WAL is still checkpointed (criterion 8).
- [x] The window opens at 1280×820 on a fresh frame and can't be resized below 900×600.
- [x] UI flow 4 passes, and all four flows are green together.

**Found (2026-12-05, probes):** SwiftUI lists no Window › Chrono item, so it's an explicit command. A launch after the app was killed with its window closed can restore a no-window state, so the scene uses `.defaultLaunchBehavior(.presented)` and `.restorationBehavior(.disabled)`, and UI tests pass `-ApplePersistenceIgnoreState YES` (spec resolved decisions 6–7). With no window, macOS can move Chrono to the background, so flow 4 accepts either running state. Dock reopen and the default frame were checked by you.

**Verification:** `make check-task`; manual Dock and close checks in `make run`
**Dependencies:** Task 7
**Files likely touched:** `App/AppDelegate.swift`, `App/ChronoApp.swift`, `ShellCommands.swift`, `RootView.swift`, `AppUITests/ShellWindowTests.swift`
**Estimated scope:** M

---

## Checkpoint C: module complete
- [x] All 10 success criteria in `spec/SPEC-app-shell.md` checked off with evidence
- [x] Your visual review of the running app in both themes against `screen.png` (criterion 1); accepted differences recorded in the spec's Resolved Decisions
- [x] `CONSTRAINTS.md` "Measured" table updated (UI flows, test count, `ChronoFeatures` coverage), in its own commit
- [x] `make check-full` green; commit with your OK; mark the spec implemented; move these files to `tasks/done/app-shell-*.md`
