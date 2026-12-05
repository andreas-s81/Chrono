# Tasks: design-system

Source: `tasks/plan.md`, `spec/SPEC-design-system.md`. Each task finishes with `make lint test` green.

---

## Task 1: Colour tokens, hex parsing and contrast tests

**Description:**
- Add the `ChronoDesignTests` test target.
- In `ChronoDesign/Theme`, add:
  - `RGBA` (8-bit channels with alpha) and `RGBA(hex:)`, which parses `#RRGGBB`/`#RRGGBBAA` and returns `nil` otherwise;
  - `Color(hex:)` and `Color(_ rgba:)`;
  - `ThemeID`;
  - `ColorTokens`, the 16 tokens from the spec table, each giving a `Color`;
  - `ChronoTheme.obsidian` and `.tokyoNight`, plus `theme(for:)`;
  - `.tintFill` (20%) and `.tintBorder` (35%) helpers;
  - the tag palette (8 presets);
  - `Contrast.ratio(_:_:)` (WCAG 2.x relative luminance), with translucent foregrounds composited over the background.

**Acceptance criteria:**
- [x] `TokenTests`: every token in both themes equals the spec table, including the ‡ values (`textMuted` `#8e8f9c`/`#868eb3`, `onAccent` = `surfaceBase`), compared field by field from `TokenFixture`. The tag palette has the 8 spec colours.
- [x] `ContrastTests`, in both themes:
  - `textPrimary`, `textSecondary` and `textMuted` reach at least 4.5:1 on all four surfaces;
  - the three accents, `statusSuccess` and `statusWarning` reach at least 4.5:1 on `surfaceBase` and `surfaceContainer`;
  - `onAccent` on `accentPrimary` reaches at least 4.5:1;
  - a known pair checks the maths: `#ffffff` on `#000000` = 21:1.
- [x] `ColorHexTests`: `#ff6b35`, `#FF6B35` and `#ff6b3580` parse, while `ff6b35`, `#ff6b3`, `#gg0000` and the empty string give `nil`.

**Verification:** `make test-unit`; `make lint`
**Dependencies:** None
**Files likely touched:** `Package.swift`, `ChronoDesign/Theme/{RGBA,ColorTokens,ChronoTheme,Contrast}.swift`, `Tests/ChronoDesignTests/{TokenFixture,TokenTests,ContrastTests,ColorHexTests}.swift`; remove the `ChronoDesign/ChronoDesign.swift` placeholder
**Estimated scope:** M

---

## Task 2: Bundled fonts and typography

**Description:**
- Download the 8 TTFs and 2 `OFL.txt` files from the pinned sources (plan → Architecture Decisions) into `ChronoDesign/Resources/Fonts/`, and write `SOURCES.md` with each file's URL and SHA-256.
- Add `resources: [.copy("Resources/Fonts")]` to the target (one folder per family; `.process` would flatten them and the two `OFL.txt` files would clash).
- Add `ChronoFonts.register()`: process scope, idempotent, falls back and logs on failure.
- Add `ChronoTextStyle` (the spec's 10 styles: font, size, weight, tracking, uppercase, tabular figures) and the `.chronoFont(_:)` view modifier.

**Acceptance criteria:**
- [x] `FontTests`:
  - after `register()`, all 8 PostScript names resolve with `NSFont(name:size:)`;
  - calling `register()` twice is harmless;
  - every file's SHA-256 matches `SOURCES.md`.
- [x] `TypographyTests`: each style's size, weight, tracking and casing match the spec table. `hero`, `popoverClock`, `metric` and `monoCaption` use JetBrains Mono with tabular figures, and the rest use Hanken Grotesk.
- [x] Both `OFL.txt` files are present, and the font files are not renamed or modified.

**Verification:** `make test-unit`; `make lint`
**Dependencies:** None
**Files likely touched:** `ChronoDesign/Resources/Fonts/*` (8 TTFs, 2 OFL, `SOURCES.md`), `Package.swift`, `ChronoDesign/Typography/{ChronoFonts,ChronoTextStyle}.swift`, `Tests/ChronoDesignTests/{FontTests,TypographyTests}.swift`
**Estimated scope:** M (mostly binary assets)

---

## Task 3: Spacing, radius, elevation, motion and the theme environment

**Description:**
- Add `Spacing` (`xxs`…`huge`), `Radius` (`sm`…`xxl`, `full`) and `Elevation` (`glow(theme:intensity:)`, `popover`).
- Add `Motion`: `pulseGlow`, `pulseDot` and `standard` specs, and `animation(_:reduceMotion:)`, which returns `nil` when Reduce Motion is on.
- Add `@Entry var chronoTheme` and `.chronoTheme(_:)` (injects the theme, forces dark appearance, sets the tint).

**Acceptance criteria:**
- [x] The scale values match the spec (tested).
- [x] `MotionTests`: with Reduce Motion, every pulse resolves to no animation; without it, durations are 2.5 s, 1.2 s and 0.2 s (criterion 7, logic part).
- [x] `ThemeSwitchingTests`: `ChronoTheme.theme(for:)` returns the matching theme for every `ThemeID`, and the environment default is Obsidian (criterion 6, logic part).

**Verification:** `make test-unit`; `make lint`
**Dependencies:** Tasks 1 and 2
**Files likely touched:** `ChronoDesign/Theme/{Scales,Motion,ThemeEnvironment}.swift`, `Tests/ChronoDesignTests/{ScaleTests,MotionTests,ThemeSwitchingTests}.swift`
**Estimated scope:** S

---

## Checkpoint A: foundations
- [x] `make lint test` green
- [x] Criteria 1, 2, 3, 6 (logic) and 7 (logic) covered by named tests

---

## Task 4: Surface and metric components

**Description:** Add `ChronoCard` (`.standard` radius 12 / `.hero` radius 16, `surfaceContainer` fill and a 1 pt `borderSubtle` border), `StatTile`, `SectionHeader`, `EmptyState`, `ChronoProgressBar` and `SegmentedDashes`. Each has a `#Preview` in both themes and accessibility labels and values.

**Acceptance criteria:**
- [x] `ChronoProgressBar.clampedFraction` clamps to 0…1 (−0.2 → 0, 1.4 → 1, NaN → 0), and `accessibilityValue` reads "68 percent".
- [x] `SegmentedDashes` with `filled: 4, total: 5` gives 4 filled and 1 empty segment. `filled > total` is clamped. Its accessibility value is "4 of 5".
- [x] `SectionHeader` shows the count as "5 entries", or "1 entry" for one.

**Verification:** `make test-unit`; `make lint`; previews compile
**Dependencies:** Task 3
**Files likely touched:** `ChronoDesign/Components/{ChronoCard,StatTile,SectionHeader,EmptyState,ProgressViews}.swift`, `Tests/ChronoDesignTests/SurfaceComponentTests.swift`
**Estimated scope:** M

---

## Task 5: Label and status components

**Description:** Add `TagPill` (`#name`, tag colour at 20% fill, mono font, `.regular`/`.compact`), `ColorDot`, `Keycap` and `StatusBadge`. The badge's dot pulses while recording, unless Reduce Motion is on. Its text is uppercased: "Recording active", "Timer paused" or "Idle".

**Acceptance criteria:**
- [x] `TagPill(name: "deepwork")` shows `#deepwork`. An invalid hex colour falls back to `accentTertiary`, with no crash. The accessibility label is "Tag deepwork".
- [x] `StatusBadge` gives the right text, colour token and `shouldPulse` for each state: pulsing only for recording, and only without Reduce Motion (criterion 7).
- [x] `Keycap("⌘1")` has the accessibility label "Command 1". Labels map ⌘ ⌥ ⇧ ⌃ ⏎ and Space to words.

**Verification:** `make test-unit`; `make lint`; previews compile
**Dependencies:** Task 3
**Files likely touched:** `ChronoDesign/Components/{TagPill,ColorDot,Keycap,StatusBadge}.swift`, `Tests/ChronoDesignTests/LabelComponentTests.swift`
**Estimated scope:** M

---

## Task 6: Control components

**Description:**
- Add `ChronoButtonStyle` in three variants:
  - `.primary`: `accentPrimary` fill with `onAccent` text and an optional pulsing glow;
  - `.secondary`: `surfaceHigh` fill with a border;
  - `.destructive`: `statusDanger`.

  Each has pressed, hover and disabled states.
- Add `ChronoSegmentedControl` (generic over a `Hashable` option, keyboard-navigable) and `ChronoTextField` (accent focus ring).

**Acceptance criteria:**
- [x] The button variants resolve to the right fill and text tokens (tested through a `resolvedColors(for:theme:)` helper). `glowing` respects Reduce Motion.
- [x] `ChronoSegmentedControl` selects an option by click and moves the selection with ← and →, staying within bounds (tested through its selection-moving function).
- [x] Every control has an accessibility label. The segmented control works as a picker for VoiceOver (`.accessibilityRepresentation`).

**Verification:** `make test-unit`; `make lint`; previews compile
**Dependencies:** Task 3
**Files likely touched:** `ChronoDesign/Components/{ChronoButtonStyle,ChronoSegmentedControl,ChronoTextField}.swift`, `Tests/ChronoDesignTests/ControlComponentTests.swift`
**Estimated scope:** M

---

## Task 7: Gallery, rendering test and `make gallery`

**Description:**
- Add `DesignGalleryView`, which shows every token swatch (with name and hex), all 10 text styles, and all 13 components in every state listed in criterion 4, for one theme.
- Add a `#Preview` per theme.
- Add `GalleryRenderingTests`, which renders both themes at scale 2 and writes PNGs when `CHRONO_GALLERY_DIR` is set. It renders through `NSHostingView`, the plan's fallback, because `ImageRenderer` draws `TextField` as a placeholder.
- Add `make gallery`.

**Acceptance criteria:**
- [x] Rendering both themes gives non-empty images, at least 1000 pt wide, with fonts registered.
- [x] `make gallery` writes `build/gallery/gallery-obsidian.png` and `gallery-tokyo-night.png`.
- [x] The gallery lists all 16 tokens, 10 styles and 13 components. A test counts the gallery's section model, so nothing can be left out silently.

**Verification:** `make test-unit`; `make gallery`, then open the PNGs
**Dependencies:** Tasks 4–6
**Files likely touched:** `ChronoDesign/Gallery/DesignGalleryView.swift`, `Tests/ChronoDesignTests/GalleryRenderingTests.swift`, `Makefile`
**Estimated scope:** M

---

## Task 8: Hex-literal lint and app wiring

**Description:**
- Extend `scripts/check-boundaries.sh`: fail on `"#RRGGBB"` string literals and on `Color(red:` under `Sources/ChronoFeatures`. (Rule B4 already matched both; it now always blocks, in its own commit.)
- `ChronoApp.init` calls `ChronoFonts.register()`, which logs `Fonts registered: N` at notice level. (Through `AppAppearance.registerFonts()` in ChronoFeatures, so the app target keeps its dependencies.)
- The root view applies `.chronoTheme(.obsidian)`. Saving the theme choice comes with `app-shell`.
- `RootView` and `StartupErrorView` use tokens instead of system styling where they show colour.

**Acceptance criteria:**
- [x] Planting `Text("x").foregroundStyle(Color(hex: "#ff0000")!)` in `ChronoFeatures` makes `make lint` fail and name the file. Lint passes again once it's removed (criterion 8).
- [x] `make run`: the window is dark with Obsidian surfaces, and the log shows `Fonts registered: 8`. `make test-ui` stays green. (Log verified 2026-12-05: `Fonts registered: 8`; the window's look is checked in the Checkpoint B visual review.)
- [x] `make lint test` is green, and the app launches (criterion 9).

**Verification:** `make lint test`; `make run` plus a log check
**Dependencies:** Task 7
**Files likely touched:** `scripts/check-boundaries.sh`, `App/ChronoApp.swift`, `ChronoFeatures/Shell/{RootView,StartupErrorView}.swift`
**Estimated scope:** S

---

## Checkpoint B: module complete
- [x] All 9 success criteria in `spec/SPEC-design-system.md` checked off with evidence
- [x] Your visual review of both gallery PNGs against `screen.png` (criterion 5): differences fixed or explicitly accepted (accepted 2026-12-05, recorded in spec Resolved Decision 4; the running app's window confirmed dark with Obsidian surfaces)
- [x] Commit with your OK; mark the spec implemented; move these files to `tasks/done/design-system-*.md`
