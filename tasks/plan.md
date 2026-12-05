# Implementation Plan: design-system

Source spec: `spec/SPEC-design-system.md` (approved 2026-12-05). Module map: `spec/capability-map.md` (module 2 of 13).
Conventions: `spec/SPEC-foundation.md`. Earlier modules are archived in `tasks/done/`.

## Overview

Fill `ChronoDesign` with:
- the two themes' colour tokens;
- typography, using 8 bundled font files, and the spacing, radius, elevation and motion scales;
- the theme environment and the `.chronoTheme(_:)` modifier;
- the 13 shared components;
- a gallery that renders everything in both themes to PNG for review against `screen.png`;
- a lint check that keeps hex colours out of feature code.

The app picks up the default Obsidian theme. Saving a theme choice belongs to `app-shell`.

## Architecture Decisions

- **Tokens are stored as hex values (`RGBA` structs) and turned into SwiftUI `Color` at the edge.** Token tests and WCAG contrast tests can then do exact maths on the same values the UI uses, with no rounding from `NSColor` colour-space conversion. `ColorTokens` holds `RGBA`; `theme.colors.textPrimary` gives a `Color`.
- **The spec's token tables live in one test fixture** (`TokenFixture.swift`) and are compared field by field against both themes, so a mismatch names the token.
- **Fonts come from pinned official sources:**
  - Hanken Grotesk: static TTFs from `googlefonts/hanken-grotesk` (the Google Fonts fork) at commit `1ab416e8`, `fonts/ttf/`; `OFL.txt` from `google/fonts/ofl/hankengrotesk`.
  - JetBrains Mono: release `v2.304`, `fonts/ttf/` and `OFL.txt` from the release zip.

  `SOURCES.md` records each file's URL and SHA-256, and a test checks the hashes. The download happens once, at implementation time. The app never fetches fonts.
- **Fonts register in process scope** through `CTFontManagerRegisterFontsForURL` in `ChronoFonts.register()`. The call is idempotent: "already registered" counts as success. `ChronoApp.init` calls it once. If registration fails, the text styles fall back to SF Pro and SF Mono (`Font.system(…, design: .monospaced)`) and log once.
- **`@Entry var chronoTheme`** in `EnvironmentValues`. `.chronoTheme(_:)` also applies `.preferredColorScheme(.dark)` and `.tint(accentPrimary)`. Components read only `@Environment(\.chronoTheme)`.
- **Logic that can be tested is pulled out of the views as plain values or functions**, and tested without rendering:
  - progress clamping;
  - dash counts;
  - pill text (`#name`);
  - the badge's text and animation decision;
  - accessibility values;
  - `Motion.animation(_:reduceMotion:)` returns `nil` when Reduce Motion is on.

  The look itself is checked with the gallery PNGs and your visual review.
- **Gallery rendering uses `ImageRenderer` in a test** (`@MainActor`) at scale 2. With `CHRONO_GALLERY_DIR` set, it writes the PNGs; `make gallery` sets it to `build/gallery/`.
- **The hex-literal lint is a second grep in `scripts/check-boundaries.sh`.** It looks for `#[0-9a-fA-F]{6}` inside string literals and `Color(red:` under `Sources/ChronoFeatures`. Tag colours are user data, so they never appear as literals.

## Dependency Graph

```
T1 Tokens, RGBA/Color(hex:), contrast maths ─┐
T2 Fonts + typography                         │   (T1 and T2 are independent; done in sequence)
T3 Scales, motion, theme environment ─────────┘   needs T1 + T2
 │
T4 Components: surfaces & metrics   (ChronoCard, StatTile, SectionHeader, EmptyState, ChronoProgressBar, SegmentedDashes)
T5 Components: labels & status      (TagPill, ColorDot, Keycap, StatusBadge)
T6 Components: controls             (ChronoButtonStyle, ChronoSegmentedControl, ChronoTextField)
 │
T7 Gallery, rendering test, make gallery
 │
T8 Hex-literal lint, app picks up the theme and fonts
```

## Task List

### Phase 1: Foundations
- [x] Task 1: Colour tokens, hex parsing and contrast tests
- [x] Task 2: Bundled fonts and typography
- [ ] Task 3: Spacing, radius, elevation, motion and the theme environment

### Checkpoint A: foundations
- [ ] `make lint test` green; criteria 1, 2, 3, 6 and 7 covered

### Phase 2: Components
- [ ] Task 4: Surface and metric components
- [ ] Task 5: Label and status components
- [ ] Task 6: Control components

### Phase 3: Review surface and guardrails
- [ ] Task 7: Gallery, rendering test and `make gallery`
- [ ] Task 8: Hex-literal lint and app wiring

### Checkpoint B: module complete
- [ ] All 9 success criteria verified with evidence
- [ ] **Your visual review** of `build/gallery/gallery-obsidian.png` and `gallery-tokyo-night.png` against `screen.png` (criterion 5)
- [ ] Commit with your OK; archive to `tasks/done/`

## Risks and Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| `ImageRenderer` produces blank output or needs a window server inside `swift test` | Medium (blocks criterion 4) | Try it first in T7 on a tiny view. Fallback: render through `NSHostingView` + `bitmapImageRepForCachingDisplay`. If both fail headless, render from the UI test target instead. Ask before changing the criterion. |
| Bundled fonts don't load from `Bundle.module` in the sandboxed app, or PostScript names differ from what's expected | Medium | T2 asserts the real PostScript names from the files (read with `CTFontManagerCreateFontDescriptorsFromURL`). T8 checks in the running app through a logged notice (`Fonts registered: 8`). |
| The look differs from `screen.png` in ways tests can't catch (spacing, weight, glow) | Medium | Your visual review is a hard gate (criterion 5). Fix in the token or component, and never patch single screens. |
| Version drift of the downloaded files | Low | SHA-256 in `SOURCES.md` plus a test. The files are committed, so there is no runtime or CI fetching. |
| Font licensing | Low | Both are under the SIL OFL 1.1, which allows bundling. `OFL.txt` ships next to the files, and the font names stay unmodified. |

## Open Questions

None. The spec's questions are resolved.
