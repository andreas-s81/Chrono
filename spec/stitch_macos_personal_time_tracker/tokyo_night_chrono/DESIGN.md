---
name: Tokyo Night Chrono
colors:
  surface: '#0e1224'
  surface-dim: '#0e1224'
  surface-bright: '#34384c'
  surface-container-lowest: '#090d1f'
  surface-container-low: '#161b2d'
  surface-container: '#1b1f31'
  surface-container-high: '#25293c'
  surface-container-highest: '#303447'
  on-surface: '#dee1fb'
  on-surface-variant: '#c3c6d3'
  inverse-surface: '#dee1fb'
  inverse-on-surface: '#2b2f43'
  outline: '#8d909d'
  outline-variant: '#434751'
  surface-tint: '#aec6ff'
  primary: '#aec6ff'
  on-primary: '#002e6b'
  primary-container: '#7aa2f7'
  on-primary-container: '#00367d'
  inverse-primary: '#305cac'
  secondary: '#d4bbff'
  on-secondary: '#3d1b72'
  secondary-container: '#56378d'
  on-secondary-container: '#c8a9ff'
  tertiary: '#7fd0ff'
  on-tertiary: '#00344a'
  tertiary-container: '#58acda'
  on-tertiary-container: '#003e57'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#d8e2ff'
  primary-fixed-dim: '#aec6ff'
  on-primary-fixed: '#001a43'
  on-primary-fixed-variant: '#0c4393'
  secondary-fixed: '#ebdcff'
  secondary-fixed-dim: '#d4bbff'
  on-secondary-fixed: '#260058'
  on-secondary-fixed-variant: '#54358a'
  tertiary-fixed: '#c5e7ff'
  tertiary-fixed-dim: '#7fd0ff'
  on-tertiary-fixed: '#001e2d'
  on-tertiary-fixed-variant: '#004c6a'
  background: '#0e1224'
  on-background: '#dee1fb'
  surface-variant: '#303447'
  active-timer: '#ff9e64'
typography:
  display-timer:
    fontFamily: JetBrains Mono
    fontSize: 48px
    fontWeight: '600'
    lineHeight: 56px
    letterSpacing: -0.04em
  display-timer-mobile:
    fontFamily: JetBrains Mono
    fontSize: 32px
    fontWeight: '600'
    lineHeight: 40px
    letterSpacing: -0.03em
  headline-lg:
    fontFamily: Hanken Grotesk
    fontSize: 28px
    fontWeight: '600'
    lineHeight: 34px
    letterSpacing: -0.02em
  headline-md:
    fontFamily: Hanken Grotesk
    fontSize: 20px
    fontWeight: '600'
    lineHeight: 26px
    letterSpacing: -0.015em
  headline-sm:
    fontFamily: Hanken Grotesk
    fontSize: 16px
    fontWeight: '600'
    lineHeight: 22px
    letterSpacing: -0.01em
  body-lg:
    fontFamily: Hanken Grotesk
    fontSize: 15px
    fontWeight: '400'
    lineHeight: 22px
    letterSpacing: -0.005em
  body-md:
    fontFamily: Hanken Grotesk
    fontSize: 13px
    fontWeight: '400'
    lineHeight: 18px
  body-sm:
    fontFamily: Hanken Grotesk
    fontSize: 11px
    fontWeight: '400'
    lineHeight: 16px
  label-code:
    fontFamily: JetBrains Mono
    fontSize: 12px
    fontWeight: '500'
    lineHeight: 16px
    letterSpacing: 0em
  label-badge:
    fontFamily: Hanken Grotesk
    fontSize: 10px
    fontWeight: '700'
    lineHeight: 14px
    letterSpacing: 0.06em
rounded:
  sm: 0.5rem
  DEFAULT: 1rem
  md: 1.5rem
  lg: 2rem
  xl: 3rem
  full: 9999px
spacing:
  gutter: 1rem
  margin: 1.25rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 0.75rem
  space-lg: 1.25rem
  space-xl: 2rem
---

## Brand & Style

This design system channels the refined, hyper-focused ethos of professional macOS utilities. Tailored for software engineers, designers, and deep-focus knowledge workers, it projects quiet competence, tactile precision, and zero-distraction flow.

The aesthetic fuses modern macOS desktop conventions with dark glassmorphism and instrument-grade utility:
- **Depth & Subtlety:** Deep indigo-slate backdrops evoke an intimate, late-night developer command center.
- **Precision Glass:** Frosted, translucent panes with ultra-fine hairline dividers ground floating panels without visual bulk.
- **Dynamic Energy:** Warm amber-orange activates states of deep work and ticking counters, while electric blue, cyan, and purple structure data, categories, and historical metrics.
- **Physicality in Flat Surfaces:** Tactile pill-shaped controls, recessed wells for passive readouts, and crisp keyboard accelerator badges impart hardware-like feedback.

## Colors

The color architecture is built strictly for dark-adapted vision, using a Tokyo Night Storm-inspired palette that prioritizes contrast hierarchy and luminous kinetic states.

### Core Canvas & Surfaces
- **Canvas Base (`#1a1b26`):** The bottom-most window layer, grounding the entire interface.
- **Surface Elevation 1 (`#1f2335`):** Primary structural panes, sidebars, and grouped lists.
- **Surface Elevation 2 (`#24283b`):** Standard cards, module containers, and interactive surfaces.
- **Surface Elevation 3 / Hairline Divider (`#292e42`):** Elevated popovers, dropdown menus, and 1px structural boundaries defining panel limits and table rows.

### Semantic & Accents
- **Active Timer (`#ff9e64`):** Warm amber-orange reserved exclusively for live time tracking, recording badges, and active countdown states. Emits a soft tinted glow when active.
- **Primary / Analytics (`#7aa2f7`):** Electric blue used for primary interactive controls, productivity graphs, focus rings, and system metadata.
- **Secondary (`#bb9af7`):** Soft purple for categorized tags, project associations, and secondary data series.
- **Tertiary (`#7dcfff`):** Crisp cyan for billable hour markers, subtle highlights, and secondary status indicators.
- **Text & Feedback Hierarchy:**
  - **High-Contrast Text (`#c0caf5`):** Dominant values, active counters, and primary headlines.
  - **Muted Text (`#a9b1d6`):** Secondary metadata, keyboard labels, and inactive states.
  - **Disabled / Hairline Text (`#565f89`):** Placeholder labels, timestamps, and inert controls.

## Typography

Typography prioritizes functional legibility and tabular synchronization inspired by native macOS design patterns.

- **Primary Typeface (Hanken Grotesk):** Delivers clean neo-grotesque geometry, neutral terminals, and high legibility at dense macOS scale (11px–15px).
- **Tabular & Monospace Engine (JetBrains Mono):** Mandated for all duration readouts, active digital timers, timestamps, and keyboard shortcut glyphs. Fixed-width numerals prevent jitter during high-frequency microsecond or second counter ticks.
- **Rhythm & Hierarchy:** Compact line-heights match desktop utility densities. Headlines remain restrained in weight (Semi-Bold) to preserve the functional, understated desktop environment.

## Layout & Spacing

The structural layout mimics a native multi-pane desktop application:

- **Grid Architecture:**
  - **Desktop (macOS Standard):** 3-pane flexible layout composed of a collapsible 220px fixed navigation sidebar, a 360px master list pane, and an expansive fluid detail/analytics canvas separated by hairline borders.
  - **Compact / Menu Bar Popover:** A singular 320px–360px fixed-width column utilizing dynamic vertical stacking.
- **Rhythm & Densities:** Based on a strict 4px sub-grid with an 8px macro-increment. Tight internal padding (`space-xs`, `space-sm`) supports compact information layouts, while structural gaps (`space-lg`, `space-xl`) delineate isolated control modules.
- **Fluid Panes & Safe Edges:** Margins are set at a tight `1.25rem` to optimize screen real estate in desktop windowed modes.

## Elevation & Depth

Visual separation relies on translucent material stacking, precise hairline rims, and localized luminance instead of drop shadows:

- **Tonal Layers:** Window frames sit on Base `#1a1b26`. Structural panes float on `#1f2335` with a 1px border of `#292e42`. Cards use `#24283b`, while popovers and floating menus utilize `#292e42` with an active inner highlight (`rgba(192, 202, 245, 0.06)`).
- **Glassmorphism & Vibrancy:** Context menus, floating timer bars, and modal overlays implement background blur (`backdrop-filter: blur(20px) saturate(180%)`) backed by 70–85% alpha-channel indigo-slate fills.
- **Hairline Strokes:** Surfaces are framed with 1px structural outlines (`#292e42`). Active or focused states shift these strokes to `rgba(255, 158, 100, 0.45)` for recording states or `rgba(122, 162, 247, 0.45)` for standard focus.
- **Luminescent Accent Glows:** Active timers omit drop shadows in favor of a radiant bloom: `box-shadow: 0 0 24px -4px rgba(255, 158, 100, 0.25)`.

## Shapes

The design system employs a refined pill-based shape language balanced by structured geometric paneling:

- **Interactive Controls (Pill / Full-Radius):** Primary timer toggles, action buttons, filter tags, and state badges use complete pill radii to convey touch and cursor affordance.
- **Containers & Windows:** Window viewports and floating cards use moderate radii (`rounded-lg` / `rounded-xl`) to preserve clean horizontal and vertical lines against screen edges while maintaining Apple human interface warmth.
- **Inner Elements:** Input wells, segmented controls, and keyboard badges adopt micro-radii to retain precise optical alignment with adjacent controls.

## Components

### Buttons
- **Timer Start/Stop (Pill Primary):** Full radius pill with warm amber-orange (`#ff9e64`) fill, dark high-contrast glyphs (`#1a1b26`), and a pulsing ambient rim glow when actively recording.
- **Secondary Actions:** Indigo-slate base (`#24283b`), 1px hairline border (`#292e42`), neutral-high text (`#c0caf5`). Shifts to `#292e42` on hover.

### Chips & Filter Tags
- Fully rounded pills displaying task categories, billable flags, and project associations.
- Inactive: Bordered by `#292e42` with muted text (`#a9b1d6`).
- Active: Tinted transparent fill (e.g., `rgba(122, 162, 247, 0.15)` for electric blue or `rgba(187, 154, 247, 0.15)` for purple) with matching accent text and an inset hairline rim.

### Input Fields & Search Bars
- Recessed indigo-slate boxes (`#1a1b26`) with 1px border (`#292e42`).
- Focus state activates an electric blue border ring (`#7aa2f7`) with a 2px diffuse outer feathering. Text defaults to clean monospace for duration values or sans-serif for task descriptions.

### Lists & Activity Rows
- Hover-activated table rows with instantaneous surface shift to `#292e42`.
- Sub-pixel hairline divider (`#292e42`) running edge-to-edge.
- Columns align duration stamps using `JetBrains Mono` for vertical optical alignment.

### Cards & Module Panes
- Grounded in `#24283b` with a 1px solid stroke (`#292e42`).
- Padded with `space-md` internally, utilizing minimal header margins to maximize visible data points.

### Keyboard Shortcut Badges (KBD)
- Distinct tactile badges displaying symbols (`⌘`, `⌥`, `↵`).
- Inset dark slate `#1a1b26` background with a prominent top border highlight (`rgba(192, 202, 245, 0.1)`) and bottom shadow to evoke physical low-profile keycaps.

### Active Recording Strip
- A persistent, slim floating bar with high-blur glassmorphic background, embedded monospace ticker in `#c0caf5`, immediate stop pill in `#ff9e64`, and live sound/activity waveform accented in `#7dcfff`.