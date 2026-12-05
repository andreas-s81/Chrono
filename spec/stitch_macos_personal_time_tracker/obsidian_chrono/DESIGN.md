---
name: Obsidian Chrono
colors:
  surface: '#121318'
  surface-dim: '#121318'
  surface-bright: '#38393e'
  surface-container-lowest: '#0d0e13'
  surface-container-low: '#1a1b20'
  surface-container: '#1e1f24'
  surface-container-high: '#292a2f'
  surface-container-highest: '#34343a'
  on-surface: '#e3e2e9'
  on-surface-variant: '#e1bfb5'
  inverse-surface: '#e3e2e9'
  inverse-on-surface: '#2f3035'
  outline: '#a98a80'
  outline-variant: '#594139'
  surface-tint: '#ffb59d'
  primary: '#ffb59d'
  on-primary: '#5d1900'
  primary-container: '#ff6b35'
  on-primary-container: '#5f1900'
  inverse-primary: '#ab3500'
  secondary: '#b0c6ff'
  on-secondary: '#002d6f'
  secondary-container: '#0456c5'
  on-secondary-container: '#c5d4ff'
  tertiary: '#ffb68d'
  on-tertiary: '#532200'
  tertiary-container: '#ea7c33'
  on-tertiary-container: '#552300'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#ffdbd0'
  primary-fixed-dim: '#ffb59d'
  on-primary-fixed: '#390c00'
  on-primary-fixed-variant: '#832600'
  secondary-fixed: '#d9e2ff'
  secondary-fixed-dim: '#b0c6ff'
  on-secondary-fixed: '#001945'
  on-secondary-fixed-variant: '#00429c'
  tertiary-fixed: '#ffdbc9'
  tertiary-fixed-dim: '#ffb68d'
  on-tertiary-fixed: '#331200'
  on-tertiary-fixed-variant: '#763300'
  background: '#121318'
  on-background: '#e3e2e9'
  surface-variant: '#34343a'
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
- **Depth & Subtlety:** Deep dark slate and charcoal backdrops evoke an intimate late-night command center.
- **Precision Glass:** Frosted, translucent panes with ultra-fine hairline dividers ground floating panels without visual bulk.
- **Dynamic Energy:** High-intensity electric amber activates states of deep work and ticking counters, while cool electric blue structures data and historical metrics.
- **Physicality in Flat Surfaces:** Tactile pill-shaped controls, recessed wells for passive readouts, and crisp keyboard accelerator badges impart hardware-like feedback.

## Colors

The color architecture is built strictly for dark-adapted vision, prioritizing contrast hierarchy and luminous kinetic states.

### Core Canvas & Surfaces
- **Canvas Base (`#141517`):** The bottom-most window layer, grounding the entire interface.
- **Surface Elevation 1 (`#1c1d22`):** Primary structural panes, sidebars, and grouped lists.
- **Surface Elevation 2 (`#26272e`):** Elevated cards, dropdown menus, and popovers.
- **Hairline Divider (`#33353e`):** 1px structural boundaries defining panel limits and table rows.

### Semantic & Accents
- **Primary / Active Timer (`#ff6b35` & `#ff8c42`):** Reserved exclusively for live time tracking, recording badges, and active countdown states. Emits a soft tinted glow when active.
- **Secondary / Analytics (`#4f86f7`):** Used for productivity graphs, categorized tags, billable hour markers, and system metadata.
- **Text & Feedback Hierarchy:**
  - **High-Contrast Text (`#f4f5f8`):** Dominant values, active counters, and primary headlines.
  - **Muted Text (`#9194a1`):** Secondary metadata, keyboard labels, and inactive states.
  - **Disabled / Hairline Text (`#575a67`):** Placeholder labels and inert controls.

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

- **Tonal Layers:** Window frames sit on Base `#141517`. Content containers float on `#1c1d22` with a 1px border of `#33353e`. Popovers and floating menus utilize `#26272e` with an active inner highlight (`rgba(255, 255, 255, 0.06)`).
- **Glassmorphism & Vibrancy:** Context menus, floating timer bars, and modal overlays implement background blur (`backdrop-filter: blur(20px) saturate(180%)`) backed by 70–85% alpha-channel charcoal fills.
- **Hairline Strokes:** Surfaces are framed with 1px structural outlines (`#33353e`). Active or focused states shift these strokes to `rgba(255, 107, 53, 0.4)` or `rgba(79, 134, 247, 0.4)`.
- **Luminescent Accent Glows:** Active timers omit drop shadows in favor of a radiant bloom: `box-shadow: 0 0 24px -4px rgba(255, 107, 53, 0.25)`.

## Shapes

The design system employs a refined pill-based shape language balanced by structured geometric paneling:

- **Interactive Controls (Pill / Full-Radius):** Primary timer toggles, action buttons, filter tags, and state badges use complete pill radii to convey touch and cursor affordance.
- **Containers & Windows:** Window viewports and floating cards use moderate radii (`rounded-lg` / `rounded-xl`) to preserve clean horizontal and vertical lines against screen edges while maintaining Apple human interface warmth.
- **Inner Elements:** Input wells, segmented controls, and keyboard badges adopt micro-radii to retain precise optical alignment with adjacent controls.

## Components

### Buttons
- **Timer Start/Stop (Pill Primary):** Full radius pill with vibrant electric amber (`#ff6b35`) fill, dark high-contrast glyphs (`#141517`), and a pulsing ambient rim glow when actively recording.
- **Secondary Actions:** Dark slate base (`#26272e`), 1px hairline border (`#33353e`), neutral-high text (`#f4f5f8`). Softens to `#33353e` on hover.

### Chips & Filter Tags
- Fully rounded pills displaying task categories, billable flags, and project associations.
- Inactive: Bordered by `#33353e` with muted text.
- Active: Tinted transparent fill (e.g., `rgba(79, 134, 247, 0.15)`) with electric blue text and an inset hairline rim.

### Input Fields & Search Bars
- Recessed slate boxes (`#141517`) with 1px border (`#33353e`).
- Focus state activates an electric blue border ring (`#4f86f7`) with a 2px diffuse outer feathering. Text defaults to clean monospace for duration values or sans-serif for task descriptions.

### Lists & Activity Rows
- Hover-activated table rows with instantaneous surface shift to `#26272e`.
- Sub-pixel hairline divider (`#33353e`) running edge-to-edge.
- Columns align duration stamps using `JetBrains Mono` for vertical optical alignment.

### Cards & Module Panes
- Grounded in `#1c1d22` with a 1px solid stroke (`#33353e`).
- Padded with `space-md` internally, utilizing minimal header margins to maximize visible data points.

### Keyboard Shortcut Badges (KBD)
- Distinct tactile badges displaying symbols (`⌘`, `⌥`, `↵`).
- Inset dark slate `#141517` background with a prominent top border highlight (`rgba(255, 255, 255, 0.1)`) and bottom shadow to evoke physical low-profile keycaps.

### Active Recording Strip
- A persistent, slim floating bar with high-blur glassmorphic background, embedded monospace ticker, immediate stop pill, and live sound/activity waveform.