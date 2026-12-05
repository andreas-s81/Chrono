# Tasks: design-system and app-shell, revision 2

Source: `tasks/plan.md`, `spec/SPEC-design-system.md`, `spec/SPEC-app-shell.md`, `spec/SPEC-foundation.md`
(Non-Functional Requirements). Each task ends with `make check-fast` green after edits and `make check-task` green
when it's done. Paths are relative to `Packages/ChronoKit/` unless they start with `App/`, `AppUITests/`,
`scripts/` or `CONSTRAINTS.md`.

---

## T0: Constraint rules B9–B20

**Description:** add the foundation NFR "planned" checks to `scripts/check-boundaries.sh` with severity `new`, and
one row each to `CONSTRAINTS.md`:

| Rule | NFR | Check (production code: `App/`, `Sources/`) |
|---|---|---|
| B9 | CC5 | no postfix `!`, `try!`, `as!` (string literals and comments stripped first) |
| B10 | MN1 | no number other than 0 or 1 inside `.padding(`, `.frame(`, `.opacity(`, `.cornerRadius(`, `.font(.system(size:`, `.animation(` in `ChronoFeatures` and `App/` |
| B11 | MN3 | no `3600`, `3_600`, `86400`, `86_400` |
| B12 | MN4 | no string literal in `accessibilityIdentifier(`, `Image(systemName:`, `systemImage:`, `Logger(subsystem:`, `UserDefaults` key arguments |
| B13 | MN6 | no `String(format:` |
| B14 | AR2 | no `import SwiftUI`/`AppKit` in `*ViewModel.swift` |
| B15 | AR4 | no `ObservableObject`, `@Published`, `@StateObject`, `@EnvironmentObject`, `import Combine` |
| B16 | AR7 | no `Timer.publish`, `Timer.scheduledTimer` |
| B17 | AR8 | `AnyView` only in `ChronoFeatures/Shell/` and `App/` |
| B18 | AR11 | no stored `static var` |
| B19 | CC2 | a file ≤ 400 lines |
| B20 | CC2 | a function ≤ 40 lines, a `body` ≤ 50 lines |

**Acceptance criteria:**
- [x] Each rule finds a planted violation in a scratch file and nothing in a clean one.
- [x] Today's tree: every finding is real and listed in this task's notes; the revisions remove them.
- [x] `make check-fast` passes (warnings only); `make floor` is clean.

**Files:** `scripts/check-boundaries.sh`, `CONSTRAINTS.md` · **Scope:** M

---

## T1: Opacity scale, injected font logger, String Catalog (design-system)

- `Opacity` in `Theme/Scales.swift` with the spec's eight values; `.tintFill`/`.tintBorder`, `Elevation.glow`,
  `Motion.pulseDotMinimumOpacity`, the button's disabled fade read from it.
- `ChronoFonts.register(logger:)`; `AppAppearance.registerFonts()` passes `LogCategory.design`'s logger.
  `ChronoCore.LogCategory` (subsystem + `app`, `persistence`, `shell`, `design`) replaces the four literals.
- `Sources/ChronoDesign/Resources/Localizable.xcstrings` with the component strings; `defaultLocalization: "en"`.

**Acceptance:** `ScaleTests` checks the opacity values; a source scan finds no `.opacity(` literal in `Components/`;
`FontTests` still pass. **Scope:** M

## T2: Pill buttons, keycap highlight, `ChronoIconButtonStyle`

**Acceptance:** `ChronoButtonStyle(…, shape:)` defaults to `.pill` for primary/secondary and `.rounded` for
destructive; test covers the resolved corner radius per shape. Keycap fill `surfaceBase` with the highlight
(test of the resolved colours). Icon button sizes `.regular`/`.compact` from named constants; test. **Scope:** M

## T3: `ProgressRing`, `ChronoSearchField`, `ShortcutHint`

**Acceptance:** `ProgressRingTests` (0, 0.9, 1, 1.25, NaN: main arc and overflow arc, percentage text);
search field label/prompt and launcher identity; `ShortcutHint` accessibility text "Toggle timer, Space".
**Scope:** M

## T4: App icon and `ChronoAppIcon`

**Acceptance:** 10 PNGs in `App/Resources/Assets.xcassets/AppIcon.appiconset` referenced by `Contents.json`;
`App/Resources/ICON-SOURCE.md`; `Sources/ChronoDesign/Resources/Images/app-icon.png`; a test loads it from
`Bundle.module`. `make build` compiles the asset catalog. **Scope:** S

## T5: Gallery without `AnyView`

**Acceptance:** `GalleryComponent: CaseIterable` lists 18 components in spec order with the states of criterion 4;
`GalleryRenderingTests` updated (no fewer assertions); `make gallery` writes both PNGs. **Scope:** M

### Checkpoint A — your visual review of `build/gallery/*.png`

---

## T6: Route and action tables, typed identifiers, catalog, view model without SwiftUI (app-shell)

- `ShellRoute`: `sidebarTitle`, `screenTitle`, `sidebarGroup` (`SidebarGroup`: workspace, projects, preferences),
  new symbols; `shortcut` in a view-side extension. `ShellAction.newTag` (⌘T).
- `ShellAccessibilityID`, `ShellSymbol`, `DefaultsKey`, `SettingKey.appearanceTheme`, `SidebarLayout`,
  `WindowLayout`; `Resources/Localizable.xcstrings` in `ChronoFeatures`.
- `RootViewModel` imports no SwiftUI.

**Acceptance:** `ShellRouteTests` table matches the revision 2 spec (titles, groups, symbols, shortcuts, ⌘T
unique); `ShellActionTests` cover 6 actions. **Scope:** M

## T7: Sidebar

**Acceptance:** header (icon + "Chrono"), WORKSPACE (3), PROJECTS & TAGS header button (`sidebar.tags`, selected
style) with `+` (`sidebar.newTag`, disabled until registered), `projectsList` slot, PREFERENCES (2), footer slot.
`ShellContent` loses `sidebarSections`/`badges`, gains `projectsList`/`quickStartHint`; `ShellContentTests` and
`ShellRenderingTests` updated without fewer assertions. **Scope:** M

## T8: Toolbar

**Acceptance:** date label from injected `TimeSource` + `Calendar` (`ToolbarDateTests`), search launcher
(`toolbar.search`, performs `.openCommandPalette`), quick-start slot, theme toggle with the theme name as its
accessibility value; theme badge and New Log button gone. **Scope:** M

## T9: Menus and UI flows

**Acceptance:** File › New Tag… ⌘T disabled; View menu uses screen titles; flow 2 also checks `sidebar.newTag` and
`toolbar.search` exist; flow 3 reads the toggle's value. `make test-ui` green (4 flows). **Scope:** S

## T10: Numbers, spec status, archive

**Acceptance:** no B9–B20 warnings; CONSTRAINTS "Measured" table updated; both specs' status "implemented";
plan and todo moved to `tasks/done/revision-2-plan.md` / `-todo.md`. **Scope:** S

### Checkpoint B — `make check-full` green; your review of `make run` in both themes

---

## Notes (2026-12-05, on completion)

- **T4:** the icon render has a backdrop, so the squircle (x/y 192…834) was cropped and re-masked on the macOS grid;
  see `App/Resources/ICON-SOURCE.md`.
- **T6:** two catalog keys differ only by "…" ("New Tag…" / "New Tag", "Settings…" / "Settings"); Xcode's string
  symbol generation rejects that, so those two set `generatesSymbol: false`. `ShellStringsTests` keeps the catalog
  and `ShellStrings` in step. `timeSource` became an environment value, injected by `App/`.
- **T9:** the menu items moved into `ShellMenuItems.swift` so a unit test can draw them; `ChronoFeatures` coverage
  rose from 83.1% to 87.3%.
- **T10, Measured table:** not edited with the code, because the floor guard flags every changed number in an
  existing row (`threshold-changed`), raised or not; as after app-shell (`1294bb2`), it goes in its own commit:
  - `ChronoCore` 97.5% (465/477); `ChronoData` 99.2% (733/739); `ChronoFeatures` 87.3% (748/857), every shell file
    but `ShellCommands` at 92–100%; `ChronoDesign` 94.8% (1667/1758)
  - unit tests 284 in 47 suites; UI flows 4; check-fast 1s; check-full 66s warm
- `make gallery` now also writes `build/gallery/shell-obsidian.png` and `shell-tokyoNight.png`.
