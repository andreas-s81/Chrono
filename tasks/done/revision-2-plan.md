# Implementation Plan: design-system and app-shell, revision 2

Source specs: `spec/SPEC-design-system.md` and `spec/SPEC-app-shell.md` (revision 2, approved 2026-12-05), plus the
Non-Functional Requirements in `spec/SPEC-foundation.md`. Module map: `spec/capability-map.md` (modules 2 and 4).
Earlier work is archived in `tasks/done/`.

## Overview

Bring the two built modules up to the per-screen designs of 2026-12-05 and hold them to the new Non-Functional
Requirements, before `timer-core` starts:
- turn the requirements' "planned" checks into boundary rules B9–B20 (warning until `CONSTRAINTS_WARN_UNTIL`);
- design-system: an `Opacity` scale, pill buttons, keycaps with a highlight, five new components, the app icon,
  and a gallery with no `AnyView`;
- app-shell: the new sidebar (Workspace, Projects & Tags, Preferences, header), the new toolbar (date, search
  field, quick-start slot, theme toggle), `newTag` ⌘T, new slots, typed identifiers and a String Catalog.

No new dependency, no schema change, no entitlement change.

## Architecture Decisions

- **Rules first.** B9–B20 land before any revision code, so their warnings list exactly what the revisions have to
  fix. They use the existing "new" severity: warn until 2026-12-19, block after. All are `grep`/`awk`/`perl`
  checks over `App/` and `Packages/ChronoKit/Sources`; tests and `AppUITests/` are exempt (MN7).
- **String Catalogs** in `ChronoDesign` and `ChronoFeatures` (`Resources/Localizable.xcstrings`,
  `defaultLocalization: "en"`). Verified on 2026-12-05 that `swift test` compiles `.xcstrings` into the resource
  bundle. Keys are the English text, so a missing entry still shows correct English.
- **Logging without repeated literals.** `ChronoCore.LogCategory` owns the subsystem and one case per module.
  `ChronoDesign` can't import `ChronoCore` (boundary), so `ChronoFonts.register(logger:)` takes its logger from
  the caller (`AppAppearance` in `ChronoFeatures`).
- **The gallery drops `AnyView`.** `GalleryComponent` becomes a `CaseIterable` enum with a `@ViewBuilder`
  `content`, which keeps the "nothing left out" tests and satisfies AR8.
- **App icon** is generated once by a script in the scratchpad from `chrono_app_icon/screen.png`: crop the squircle,
  re-mask it with a continuous rounded rectangle on the macOS icon grid (824 pt body on a 1024 canvas), export the
  ten `AppIcon.appiconset` sizes and a 128 px `app-icon.png` for `ChronoAppIcon`. `App/Resources/ICON-SOURCE.md`
  records how.
- **View models lose SwiftUI.** `RootViewModel` imports `Observation`, `ChronoCore` and `ChronoDesign` only for
  `ThemeID`/`ChronoTheme` — `ChronoDesign` imports SwiftUI, so the AR2 check reads the view model file's own
  imports, which is what the rule says. `ShellRoute.shortcut` (a `KeyboardShortcut`) moves to a view-side extension.
- **Sidebar tags header** is a `Button` that selects `.tags`, keeps the identifier `sidebar.tags` and shows the
  selected style, so UI flow 2 still clicks `sidebar.tags`.

## Dependency Graph

```
T0 Constraint rules B9–B20 (+ CONSTRAINTS.md rows)
 │
T1 Opacity scale, logging, String Catalog in ChronoDesign ──→ T2 Pill buttons, keycap highlight, icon button
 │                                                              │
 │                                                     T3 ProgressRing, search field, shortcut hint
 │                                                              │
 T4 App icon assets + ChronoAppIcon ───────────────────→ T5 Gallery without AnyView, 18 components
                                                                │
T6 ShellRoute / ShellAction tables, typed ids, String Catalog in ChronoFeatures, view model without SwiftUI
 │
T7 Sidebar: header, three groups, tags header + `+`, new slots
 │
T8 Toolbar: date, search field, quick-start slot, theme toggle value
 │
T9 Menus: New Tag ⌘T; UI flows 2 and 3 updated
 │
T10 Measure, CONSTRAINTS.md numbers, spec status, archive plan
```

## Task List

### Phase 0
- [x] T0: Constraint rules B9–B20

### Phase 1: design-system revision 2
- [x] T1: Opacity scale, injected font logger, String Catalog
- [x] T2: Pill buttons, keycap highlight, `ChronoIconButtonStyle`
- [x] T3: `ProgressRing`, `ChronoSearchField`, `ShortcutHint`
- [x] T4: App icon assets and `ChronoAppIcon`
- [x] T5: Gallery without `AnyView`, all 18 components

### Checkpoint A
- [x] `make check-task` green; `make gallery` writes both PNGs
- [ ] your visual review of `build/gallery/gallery-*.png` (spec criterion 5)

### Phase 2: app-shell revision 2
- [x] T6: Route and action tables, typed identifiers, String Catalog, view model without SwiftUI
- [x] T7: Sidebar
- [x] T8: Toolbar
- [x] T9: Menus and UI flows
- [x] T10: Numbers, spec status, archive

### Checkpoint B
- [x] `make check-full` green (66 s warm); no B9–B20 warnings; 4/4 UI flows
- [ ] your visual review of `make run` in both themes (criterion 1); `build/gallery/shell-*.png` shows the shell with stub slots

## Risks and Mitigations

| Risk | Impact | Mitigation |
|------|--------|------------|
| Regex rules give false positives (force unwrap in strings, `!` negation) | Noise, then blocked commits after 2026-12-19 | Strip string literals and comments before matching (perl); test each rule against the current tree before relying on it |
| The floor guard counts fewer `#expect` when tests for removed API (badges, theme badge) go | `make floor` fails | Replace each removed assertion with one for the new API in the same file |
| `MenuBarExtra` later needs a toolbar hint state | Slot API churn | The hint is a whole-view slot owned by `menu-bar`; the shell knows nothing about its state |
| Icon crop looks wrong at 16 pt | Blurry Dock/Finder icon | Review the generated sizes; the source is a render, so accept it for V1 and note it in `ICON-SOURCE.md` |

## Open Questions

None. The Tokyo icon was decided on 2026-12-05 (Obsidian only).
