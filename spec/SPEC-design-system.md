# Spec: design-system — V1

Status: revision 2 implemented (2026-12-05). Revision 1 was implemented on 2026-12-05.
Module id: `design-system` (see `spec/capability-map.md`). Depends on: `foundation`.
Inherits tech stack, commands, layout, code style, testing, boundaries and Non-Functional Requirements from `spec/SPEC-foundation.md`. Only differences and additions are listed here.
Visual source of truth, all in `spec/stitch_macos_personal_time_tracker/`: the token matrix in section 3 of `chrono_full_app_documentation_package.txt`; the walkthrough prototype `chrono_interactive_walkthrough_demo/` (`code.html`, `screen.png`; revision 1 was reviewed against it); the per-screen designs (`chrono_active_tracker_today/`, `chrono_active_tracker_today_tokyo_night/` and the other screen folders) for revision 2; the app icon in `chrono_app_icon/`.

## Objective

Give every Chrono screen one shared visual language, so feature modules put screens together from tokens and components and never invent colours, fonts or spacing. Both themes from the design ship:
- **Obsidian Chrono** (the default);
- **Tokyo Night Storm**.

Switching between them recolours the whole app at runtime with no relaunch.

Done looks like this:
- `ChronoDesign` provides the theme tokens, typography, spacing scale, fonts and the shared components listed below;
- a gallery view shows all of them in both themes;
- a reviewer can compare the gallery against the walkthrough prototype and the per-screen designs.

**In scope:** the tokens and themes, typography and bundled fonts, spacing, radius and elevation scales, motion, shared components used by two or more modules, the gallery, and theme switching through the SwiftUI environment.

**Not in scope** (owned elsewhere):
- screen layouts;
- the sidebar (`app-shell`);
- the timeline grid and charts (`timeline`, `analytics`);
- **saving** the chosen theme (`app-shell` stores ChronoCore's `AppearanceTheme` through `SettingsStore` and maps it to a `ThemeID`; ChronoDesign depends on nothing);
- duration formatting, such as `01:42:24` or `5h 24m` (`timer-core`, in `ChronoCore`).

## Tokens

### Colour tokens

Values marked * are from the design's token matrix. Values marked † don't appear in the matrix: they are taken from the prototype's classes or chosen from the theme's palette, and you confirmed them on 2026-12-05. Values marked ‡ deliberately differ from the design, for accessibility (Resolved Decisions).

| Token | Purpose | Obsidian Chrono | Tokyo Night Storm |
|---|---|---|---|
| `surfaceDim` | Area behind the window (popover backdrop) | `#0c0d12` † (prototype `surface.dim`) | `#0a0d1b` † |
| `surfaceBase` | Window canvas | `#121318` * | `#0e1224` * |
| `surfaceLow` | Sidebar, secondary panels | `#1a1b20` * | `#161b2d` * |
| `surfaceContainer` | Cards, popovers, rows | `#202127` * | `#1f2335` * |
| `surfaceHigh` | Hover, toolbars, secondary buttons | `#282930` * | `#24283b` * |
| `accentPrimary` | Live timer, primary buttons, focus, selection | `#ff6b35` * | `#7aa2f7` * |
| `accentSecondary` | Milestones, secondary indicators | `#f9a03f` * | `#7dcfff` * |
| `accentTertiary` | Alternate category | `#4ea8de` * | `#bb9af7` * |
| `textPrimary` | Headings, clock | `#f4f4f6` * | `#c0caf5` * |
| `textSecondary` | Body, table data | `#a2a3b0` * | `#a9b1d6` * |
| `textMuted` | Hotkey hints, empty states | `#8e8f9c` ‡ (design `#626370`) | `#868eb3` ‡ (design `#565f89`) |
| `borderSubtle` | Card borders, dividers | `rgba(255,255,255,0.08)` * | `rgba(52,56,76,0.60)` * |
| `statusSuccess` | Positive deltas (`+38m`) | `#34d399` † (prototype `emerald-400`) | `#9ece6a` † |
| `statusWarning` | Paused badge | `#facc15` † (prototype `yellow-400`) | `#e0af68` † |
| `statusDanger` | Destructive actions, overlap warnings | `#f25f5c` † | `#f7768e` † |
| `onAccent` | Text and icons on `accentPrimary` fills | `#121318` ‡ (design: white) | `#0e1224` ‡ (design: white) |

Translucent fills use the token with an opacity, as in the prototype: tinted badges and pills at 20% fill with a 30–40% border, and the active-button glow at 25–55%. These are helpers on `Color` in `ChronoDesign` (`.tintFill`, `.tintBorder`), not extra tokens.

**Tag colour palette:** 8 presets offered when creating a tag, taken from both themes' accents:
`#ff6b35`, `#f9a03f`, `#4ea8de`, `#7dcfff`, `#7aa2f7`, `#bb9af7`, `#2ec4b6`, `#f7768e`.
Tag colours are user data, so they don't change with the theme.

### Typography

| Style | Font | Size / weight | Extras | Used for |
|---|---|---|---|---|
| `hero` | JetBrains Mono | 72 / SemiBold | tabular figures | Main stopwatch |
| `popoverClock` | JetBrains Mono | 40 / SemiBold | tabular | Menu bar popover stopwatch |
| `metric` | JetBrains Mono | 24 / Bold | tabular | KPI values (`05:24`, `68%`) |
| `sectionHeader` | Hanken Grotesk | 18 / SemiBold | tracking −0.015 em | Card and section titles |
| `body` | Hanken Grotesk | 14 / Regular | line height 1.4 | Rows, inputs |
| `bodyEmphasis` | Hanken Grotesk | 14 / Medium | | Row titles |
| `caption` | Hanken Grotesk | 12 / Regular | | Secondary lines |
| `monoCaption` | JetBrains Mono | 12 / Medium | tabular | Times (`14:18 – 16:00`), durations in rows |
| `label` | Hanken Grotesk | 11 / SemiBold | UPPERCASE, tracking 0.05 em | Keycaps, badges, overline labels ("ELAPSED TIME") |
| `micro` | Hanken Grotesk | 10 / Medium | | Theme badge, dense chips |

- Fonts are bundled from their official sources under the SIL Open Font License (interpretation 11):
  - Hanken Grotesk: Regular, Medium, SemiBold, Bold;
  - JetBrains Mono: Regular, Medium, SemiBold, Bold.
- They live in `ChronoDesign/Resources/Fonts/<Family>/` with `OFL.txt` for each family. `SOURCES.md` records each file's URL, version and SHA-256.
- `ChronoFonts.register()` registers them once at launch through `CTFontManagerRegisterFontsForURL`, in process scope. If registration fails, the styles fall back to SF Pro and SF Mono and a warning is logged. Nothing crashes.

### Spacing, radius, elevation, motion

- **Spacing scale (pt):** `xxs 2`, `xs 4`, `sm 6`, `md 8`, `lg 12`, `xl 16`, `xxl 20`, `xxxl 24`, `huge 32`. These match the prototype's `p-1`…`p-6` and `gap-*`.
- **Radius:**
  - `sm 4`: keycaps;
  - `md 6`: chips;
  - `lg 8`: buttons, inputs, rows;
  - `xl 12`: cards;
  - `xxl 16`: hero card, popover;
  - `full`: pills, dots.
- **Elevation:** surfaces are separated by colour and a 1 pt `borderSubtle` border, not by shadows. The only shadows are:
  - `glow`: the active primary button, accent colour at 25% opacity, 16 pt radius, pulsing to 55% and 28 pt;
  - `popover`: the menu bar popover, black at 50%, 24 pt radius.
- **Motion:**
  - `pulseGlow`: 2.5 s ease-in-out loop on the recording button;
  - `pulseDot`: 1.2 s loop, opacity 1 → 0.4 and scale 1 → 0.85, on the recording dot;
  - `standard`: 0.2 s ease-out for hover and selection.

  With **Reduce Motion** on, the pulses become static (full opacity, no glow animation).

  The recording dot also holds still while its window can't be seen (closed, minimised, hidden or covered), because a looping animation keeps drawing there (foundation QA2; added 2026-12-06, pending your review).
- **Appearance:** both themes are dark. The theme modifier forces `.preferredColorScheme(.dark)`, so system light mode doesn't produce mixed native controls. Surfaces are flat colours, not window vibrancy, to match the design.

## Theme API

```swift
public enum ThemeID: String, CaseIterable, Codable, Sendable { case obsidian, tokyoNight }

public struct ChronoTheme: Sendable, Equatable {
    public let id: ThemeID
    public let colors: ColorTokens          // the table above, as SwiftUI `Color`s
    public static let obsidian: ChronoTheme
    public static let tokyoNight: ChronoTheme
    public static func theme(for id: ThemeID) -> ChronoTheme
}

extension EnvironmentValues { @Entry public var chronoTheme: ChronoTheme = .obsidian }

extension View {
    /// Injects the theme, forces dark appearance and sets `.tint(accentPrimary)`.
    public func chronoTheme(_ theme: ChronoTheme) -> some View
}

// Feature code:
struct ElapsedCard: View {
    @Environment(\.chronoTheme) private var theme
    let elapsed: String
    var body: some View {
        ChronoCard(style: .hero) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Elapsed Time").chronoFont(.label).foregroundStyle(theme.colors.textMuted)
                Text(elapsed).chronoFont(.hero).foregroundStyle(theme.colors.textPrimary)
            }
        }
    }
}
```

`Color(hex:)` parses `#RRGGBB` and `#RRGGBBAA`, returning `nil` for invalid input. It is `public`, for **user data** such as tag colours. Feature code must still never contain hex literals (foundation boundary).

## Components

Each component is used by at least two modules, takes its styling only from the environment theme, has accessibility labels, and appears in the gallery.

| Component | Visual reference | Consumers | API sketch |
|---|---|---|---|
| `ChronoCard` | KPI cards, hero card, timeline log | tracker, analytics, tags, schedule, portability | `ChronoCard(style: .standard \| .hero, content:)` |
| `StatTile` | "Logged Today 05:24 / 8h 00m" | tracker, analytics | `StatTile(title:, value:, trailing:, footer:)` |
| `TagPill` | `#deepwork` | tracker, timeline, tags, menu-bar, command-palette | `TagPill(name:, colorHex:, size: .regular \| .compact)` |
| `BlockSurface` (added with timeline) | a timeline block: tag colour at 20% (8% dimmed), border in the tag colour or the accent when selected, all text `textPrimary` | timeline | `.modifier(BlockSurface(color:, emphasis: .regular \| .dimmed \| .outlined))` |
| `ColorDot` | Sidebar tag dots, entry dots | app-shell, tracker, timeline, tags | `ColorDot(colorHex:, diameter:)` |
| `Keycap` | `⌘1`, `⌥Space` | app-shell, tracker, menu-bar, command-palette | `Keycap("⌘1")` |
| `ChronoProgressBar` | Daily target bar | tracker, menu-bar, app-shell | `ChronoProgressBar(fraction:)`, clamps to 0…1 |
| `SegmentedDashes` | Focus-session dashes | tracker, analytics | `SegmentedDashes(filled:, total:)` |
| `StatusBadge` | "● RECORDING ACTIVE" / "TIMER PAUSED" | tracker, menu-bar | `StatusBadge(state: .recording \| .paused \| .idle)` |
| `ChronoButtonStyle` | "Pause (Space)", "Stop & Commit ⌘⏎" | everywhere | `.buttonStyle(.chrono(.primary \| .secondary \| .destructive, glowing:))` |
| `ChronoSegmentedControl` | `15m · 30m · 60m`, `7D · 30D · 90D · YTD` | timeline, analytics | `ChronoSegmentedControl(selection:, options:)`; *(rev. 3, 2026-12-06)* a labelled group of selectable buttons, no longer a picker representation: the picker's radio buttons did not line up with the drawn segments, so UI clicks missed |
| `SectionHeader` | "TODAY'S TIMELINE LOG  5 entries" | tracker, analytics, tags | `SectionHeader(title:, count:, trailing:)` |
| `EmptyState` | Placeholder views | all screens | `EmptyState(symbol:, title:, message:)` |
| `CardHeader` *(rev. 3, 2026-12-06)* | a settings card's symbol, title and subtitle over a hairline | schedule, data-portability | `CardHeader(symbol:, title:, subtitle:, trailing:)` |
| `CardDivider` *(rev. 3)* | the hairline between a card's sections | schedule, data-portability | `CardDivider()` |
| `SettingRow` *(rev. 3)* | a setting's title over its explanation, control at the end | schedule, data-portability | `SettingRow(title:, detail:, control:)` |
| `ChoiceTile` *(rev. 3)* | the day chips, rhythm and frequency tiles | schedule, data-portability | `ChoiceTile(title:, value:, isSelected:)` |
| `ChronoTextField` | "Current focus item" input | tracker, timeline, tags | `ChronoTextField(_:, text:)`, with the accent focus ring; revision 2: recessed well |
| `ProgressRing` *(rev. 2)* | "Daily Target 90 %" ring with "6h" centre; popover "Today's Focus" | tracker, menu-bar, schedule | `ProgressRing(fraction:, centerLabel:, diameter: .regular \| .compact)`; a fraction over 1 shows a full ring with an overflow arc in `accentSecondary` |
| `ChronoSearchField` *(rev. 2)* | Toolbar "Quick search or command… ⌘K"; "Filter tags…" | app-shell, tags, command-palette | `ChronoSearchField(_:, text:)` for real input, `ChronoSearchField.button(_:, shortcut:, action:)` for the toolbar's launcher look |
| `ShortcutHint` *(rev. 2)* | "Space Toggle timer", "⌥Space quick start" | tracker, menu-bar, app-shell | `ShortcutHint(keys:, label:)` = `Keycap` + `caption` label; VoiceOver reads "Toggle timer, Space" (one element over the label that speaks the keys; the keycap itself is hidden, since an element spanning it failed the contrast audit) |
| `ChronoIconButtonStyle` *(rev. 2)* | Sidebar `+`, row edit / more, popover trash, open-window and gear buttons | app-shell, tracker, menu-bar, tags, timeline | `.buttonStyle(.chronoIcon(size: .regular \| .compact))`; a label is required by the API (`Button(_:systemImage:action:)`), the icon is shown |
| `ChronoAppIcon` *(rev. 2)* | Sidebar header logo | app-shell, menu-bar | `ChronoAppIcon(size:)`, the app icon as an image asset in `ChronoDesign` |

**Gallery:** `ChronoDesign/Gallery/DesignGalleryView` shows every token swatch, typography style and component state in both themes. It has `#Preview`s for each theme, and a test renders it to PNG (see Testing).

## Revision 2 (2026-12-05)

The per-screen designs, the theme `DESIGN.md` notes and the app icon arrived after revision 1 was built. Revision 2 adds what they need and keeps every revision 1 token.

### Adopted

1. **`Opacity` scale** (foundation MN1), replacing the literal opacities in components: `disabled 0.4`, `hover 0.6`, `tintFill 0.2`, `tintBorder 0.35`, `glowRest 0.25`, `glowPeak 0.55`, `pulseDotMinimum 0.4`, `keycapHighlight 0.1`, and from revision 3 (2026-12-06) `chartMuted 0.45` for chart marks set back behind the others. `.tintFill` / `.tintBorder` read from it.
2. **Pill-shaped buttons.** Every per-screen design shows the timer and primary actions (Pause, Log Entry, Create Tag, the popover's Pause and Stop) as full-radius pills. `ChronoButtonStyle` gains `shape: .pill | .rounded`; `.pill` is the default for `.primary` and `.secondary`, `.rounded` (radius `lg`) stays for dense rows and sheets.
3. **Recessed inputs.** Text and search fields sit in a well: `surfaceBase` fill, 1 pt `borderSubtle`, accent focus ring (`DESIGN.md` "Input Fields", matching the screens).
4. **Keycaps with a top highlight:** `surfaceBase` fill, 1 pt top edge in `textPrimary` at `Opacity.keycapHighlight` (`DESIGN.md` "Keyboard Shortcut Badges"). The uppercase `label` style stays (resolved decision 4).
5. **Five new components**: `ProgressRing`, `ChronoSearchField`, `ShortcutHint`, `ChronoIconButtonStyle` and `ChronoAppIcon` (table above).
6. **App icon** from `chrono_app_icon/screen.png`: the 1024 px render includes a backdrop around the squircle, so the squircle is cut out (transparent corners) and exported at every macOS size (16–1024 pt, @1x and @2x) into `App/Resources/Assets.xcassets/AppIcon.appiconset`. The same artwork, at 64 px, is the `ChronoAppIcon` image in `ChronoDesign`. Source, crop and sizes are recorded in `App/Resources/ICON-SOURCE.md`.

### Not adopted

- **The `DESIGN.md` colour sets** (Material-style `primary`/`surface-container-*` values, Tokyo canvas `#1a1b26`, Obsidian `#141517`): they disagree with the token matrix and with the screens rendered from it. Tokens stay as in the tables above (capability-map interpretation 15).
- **Tokyo Night's orange `active-timer` (`#ff9e64`)**: the Tokyo Night tracker screen draws the live timer in `accentPrimary` blue, as the token matrix does.
- **The `DESIGN.md` type scale** (`display-timer` 48 px, `body-md` 13 px, …): the screens use the revision 1 scale; Typography is unchanged.
- **Glassmorphism and backdrop blur**: the Never rule on vibrancy materials stands. Surfaces stay flat tokens.

## Accessibility

- `textPrimary` and `textSecondary` reach **at least 4.5:1** against all four surfaces in both themes. This is already true: 5.8–16.9:1.
- `accentPrimary`, `accentSecondary`, `accentTertiary`, `statusSuccess` and `statusWarning`, used as text or meaningful icons, reach at least 4.5:1 on `surfaceBase` and `surfaceContainer`. This is already true.
- `onAccent` on `accentPrimary` reaches at least 4.5:1: 6.5:1 (Obsidian) and 7.4:1 (Tokyo).
- `textMuted` reaches at least 4.5:1 against all four surfaces in both themes: 4.5–5.8:1.
- Colour is never the only signal:
  - `StatusBadge` always includes text;
  - `TagPill` always includes the name;
  - progress bars expose `accessibilityValue` as a percentage.
- Every component works with keyboard focus and VoiceOver. Buttons show their shortcut in the accessibility hint.

## Testing Strategy (additions)

| Level | Location | Covers |
|---|---|---|
| Unit | `Tests/ChronoDesignTests/TokenTests` | Every token in both themes equals the hex in this spec, table-driven from one fixture. |
| Unit | `Tests/ChronoDesignTests/ContrastTests` | WCAG contrast ratios for the pairs in Accessibility, computed from the tokens. |
| Unit | `Tests/ChronoDesignTests/ScaleTests` *(rev. 2)* | The `Opacity` scale values equal this spec; no component file under `Components/` contains an `.opacity(` numeric literal (source scan, MN1). |
| Unit | `Tests/ChronoDesignTests/ProgressRingTests` *(rev. 2)* | Fraction clamping and the overflow arc for 0, 0.9, 1 and 1.25; the accessibility value reads as a percentage. |
| Unit | `Tests/ChronoDesignTests/ColorHexTests` | `Color(hex:)` with valid, lowercase, 8-digit and invalid input. |
| Unit | `Tests/ChronoDesignTests/FontTests` | After `ChronoFonts.register()`, all 8 PostScript names resolve through `NSFont(name:size:)`. Registering twice is harmless. |
| Rendering | `Tests/ChronoDesignTests/GalleryRenderingTests` | `DesignGalleryView` renders in both themes without failing, through `NSHostingView` at scale 2 (`ImageRenderer` draws AppKit-backed controls such as `TextField` as a placeholder). With `CHRONO_GALLERY_DIR` set, it writes `gallery-obsidian.png` and `gallery-tokyo-night.png` there. |

New command: `make gallery` renders both PNGs to `build/gallery/` for visual review against the designs.

`ChronoDesignTests` is a new test target. `ChronoDesign` gains a `resources: [.copy("Resources/Fonts")]` entry for the fonts, one folder per family (`HankenGrotesk/`, `JetBrainsMono/`). `.copy` keeps the folders; `.process` would flatten them, and the two `OFL.txt` files would clash.

## Boundaries (differences from foundation)

- **Always:**
  - Add new colours as tokens in both themes at once.
  - Add each new component to the gallery.
  - Keep the token-table test in sync with this spec.
- **Ask first:**
  - Changing any * value, because that departs from the design.
  - Adding a third theme or a light mode.
  - Adding font files or families.
- **Never:**
  - Fetch fonts at runtime.
  - Use system accent colour or vibrancy materials in place of tokens.
  - Ship a component that only works in one theme.

## Success Criteria

1. `TokenTests` pass: every token in both themes matches the tables above, including the ‡ adjustments.
2. `ContrastTests` pass for every pair listed under Accessibility.
3. `FontTests` pass. `Resources/Fonts/` holds 8 font files, 2 `OFL.txt` files and a `SOURCES.md` whose SHA-256 sums match the files.
4. `make gallery` writes two PNGs. They show every token, every typography style and all 22 components (13 from revision 1, 5 from revision 2, 4 from revision 3), including each component's states:
   - `StatusBadge`: recording, paused, idle;
   - `ChronoButtonStyle`: primary, secondary, destructive, and glowing;
   - `ChronoProgressBar`: 0%, 68%, 100%;
   - `ProgressRing`: 0%, 90%, 100%, and over 100%;
   - `ChronoButtonStyle` revision 2: pill and rounded shapes;
   - `ChronoIconButtonStyle`: normal, hover, disabled.
5. Visual review: you compare `gallery-obsidian.png` against the walkthrough prototype (revision 1) and the per-screen designs (revision 2) and judge colours, fonts, radii and pill and keycap styles to match, apart from differences we agreed on.
6. Runtime switching: a view model test (`ThemeSwitchingTests`) shows that changing the injected `ThemeID` changes the resolved `ChronoTheme`. In the app (with `app-shell`), switching needs no relaunch.
7. With Reduce Motion on, `StatusBadge` and the glowing button style don't animate (covered by a unit test of the motion helper that reads the setting).
8. No feature code outside `ChronoDesign` contains a hex colour literal. `make lint` gains a check for `#[0-9a-fA-F]{6}` and `Color(red:` under `Sources/ChronoFeatures`.
9. `make lint test` is green, and the app still launches.

## Out of Scope (Deferred)

- **Light mode and a light Obsidian theme:** the designs are dark-only.
- **User-defined themes and following the system accent colour:** two fixed themes in V1.
- **Larger text sizes or Dynamic Type scaling:** macOS has no Dynamic Type. Revisit if readability needs it.
- **The SCREEN_4 comparison view:** a design artefact (interpretation 10). The gallery replaces it for review.
- **Chart styling (donut, heatmap, curves):** owned by `analytics`, which builds on these tokens.

## Resolved Decisions

1. **`textMuted` lightened** to the minimum that passes WCAG AA on every surface: Obsidian `#8e8f9c`, Tokyo `#868eb3`.
2. **Primary buttons use dark text** (`onAccent` = the theme's `surfaceBase`) instead of the prototype's white.
3. **Status colours and Tokyo `surfaceDim`** confirmed as proposed.
4. **Accepted differences from the walkthrough prototype** (visual review, criterion 5, 2026-12-05):
   - Cards use `surfaceContainer`, one step lighter than the prototype's `surfaceLow`. Progress tracks and empty dashes use `surfaceHigh` so they stay visible on it.
   - Keycaps use the uppercase `label` style (`⌥SPACE`); the prototype doesn't uppercase them.
   - Tag pills use `monoCaption` (12 pt) in both sizes; `.compact` only tightens the padding. The prototype uses 10–11 px.
   - With Reduce Motion on, every motion resolves to no animation, including the 0.2 s `standard` hover and selection fade, not only the pulses.
5. **One app icon: Obsidian only** (2026-12-05). The Tokyo Night restyle (`restyle_this_native_macos_app_icon_…/`) is not shipped and the Dock icon doesn't follow the theme, so no AppKit icon switching is needed.
