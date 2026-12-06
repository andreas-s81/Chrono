---
name: Catppuccin Chrono
colors:
  surface: '#121221'
  surface-dim: '#121221'
  surface-bright: '#383849'
  surface-container-lowest: '#11111b'
  surface-container-low: '#1a1a2a'
  surface-container: '#313244'
  surface-container-high: '#292839'
  surface-container-highest: '#333344'
  on-surface: '#e3e0f7'
  on-surface-variant: '#cdc3d1'
  inverse-surface: '#e3e0f7'
  inverse-on-surface: '#2f2f40'
  outline: '#968e9a'
  outline-variant: '#4a444f'
  surface-tint: '#d9b9ff'
  primary: '#e2c7ff'
  on-primary: '#3f1e66'
  primary-container: '#cba6f7'
  on-primary-container: '#57377f'
  inverse-primary: '#704f98'
  secondary: '#80d3e2'
  on-secondary: '#00363d'
  secondary-container: '#00707e'
  on-secondary-container: '#a2f1ff'
  tertiary: '#ffc6a4'
  on-tertiary: '#4f2504'
  tertiary-container: '#eca77c'
  on-tertiary-container: '#6c3b19'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#eedbff'
  primary-fixed-dim: '#d9b9ff'
  on-primary-fixed: '#290350'
  on-primary-fixed-variant: '#57377f'
  secondary-fixed: '#9cefff'
  secondary-fixed-dim: '#80d3e2'
  on-secondary-fixed: '#001f24'
  on-secondary-fixed-variant: '#004f58'
  tertiary-fixed: '#ffdbc8'
  tertiary-fixed-dim: '#feb78a'
  on-tertiary-fixed: '#311300'
  on-tertiary-fixed-variant: '#6b3a18'
  background: '#121221'
  on-background: '#e3e0f7'
  surface-variant: '#333344'
  surface-base: '#1e1e2e'
  surface-low: '#181825'
  surface-high: '#45475a'
  text-primary: '#cdd6f4'
  text-secondary: '#bac2de'
  text-muted: '#6c7086'
  border-subtle: '#45475a'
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

This design system channels the refined, hyper-focused ethos of professional macOS utilities, reimagined through a warm, late-night pastel lens. Tailored for software engineers, designers, and deep-focus knowledge workers, it projects quiet competence, tactile precision, and zero-distraction flow.

The aesthetic fuses modern macOS desktop conventions with dark glassmorphism and instrument-grade utility:
- **Depth & Subtlety:** Deep Mocha indigo-slate backdrops (`#1e1e2e` and `#181825`) evoke an intimate, low-fatigue late-night command center.
- **Precision Glass:** Frosted, translucent panes with ultra-fine hairline dividers (`#45475a`) ground floating panels without visual bulk.
- **Dynamic Energy:** Luminous Mauve (`#cba6f7`) activates states of deep work and ticking counters, while cool Sky (`#89dceb`) structures data and historical metrics, and warm Peach (`#fab387`) highlights secondary states.
- **Physicality in Flat Surfaces:** Tactile pill-shaped controls, recessed wells for passive readouts, and crisp keyboard accelerator badges impart hardware-like feedback.

## Colors

The color architecture is built strictly for dark-adapted vision using the Catppuccin Mocha palette, prioritizing contrast hierarchy and luminous kinetic states.

### Core Canvas & Surfaces
- **Surface Base (`#1e1e2e`):** The primary window layer, grounding the entire interface.
- **Surface Low (`#181825`):** Secondary structural panes, sidebars, and grouped lists.
- **Surface Container Lowest (`#11111b`):** Recessed wells, input fields, and keyboard shortcut badges.
- **Surface Container (`#313244`):** Elevated cards, active list rows, and grouped modules.
- **Surface High (`#45475a`):** Hover states, dropdown menus, popovers, and 1px structural hairline dividers.

### Semantic & Accents
- **Primary / Mauve (`#cba6f7`):** Reserved for live time tracking, recording badges, primary action pills, and active countdown states. Emits a soft tinted glow when active.
- **Secondary / Sky (`#89dceb`):** Used for productivity graphs, categorized tags, billable hour markers, focus rings, and system metadata.
- **Tertiary / Peach (`#fab387`):** Highlights warm status indicators, streak markers, and secondary attention states.
- **Text & Feedback Hierarchy:**
  - **Primary Text (`#cdd6f4`):** Dominant values, active counters, and primary headlines.
  - **Secondary Text (`#bac2de`):** Supporting metadata, keyboard labels, and inactive states.
  - **Muted Text (`#6c7086`):** Placeholder labels, disabled states, and inert controls.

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

- **Tonal Layers:** Window frames sit on Surface Base (`#1e1e2e`), with sidebars and secondary panes on Surface Low (`#181825`). Content containers float on Surface Container (`#313244`) with a 1px border of `#45475a`. Popovers and floating menus utilize Surface High (`#45475a`) with an active inner highlight (`rgba(205, 214, 244, 0.06)`).
- **Glassmorphism & Vibrancy:** Context menus, floating timer bars, and modal overlays implement background blur (`backdrop-filter: blur(20px) saturate(180%)`) backed by 70–85% alpha-channel Mocha fills.
- **Hairline Strokes:** Surfaces are framed with 1px structural outlines (`#45475a`). Active or focused states shift these strokes to `rgba(203, 166, 247, 0.45)` or `rgba(137, 220, 235, 0.45)`.
- **Luminescent Accent Glows:** Active timers omit drop shadows in favor of a radiant bloom: `box-shadow: 0 0 24px -4px rgba(203, 166, 247, 0.25)`.

## Shapes

The design system employs a refined pill-based shape language balanced by structured geometric paneling:

- **Interactive Controls (Pill / Full-Radius):** Primary timer toggles, action buttons, filter tags, and state badges use complete pill radii (`9999px`) to convey touch and cursor affordance.
- **Containers & Windows:** Window viewports and floating cards use generous radii (`rounded-lg` / `rounded-xl`) to preserve clean horizontal and vertical lines against screen edges while maintaining Apple human interface warmth.
- **Inner Elements:** Input wells, segmented controls, and keyboard badges adopt `rounded-sm` (`0.5rem`) to retain precise optical alignment with adjacent controls.

## Components

### Buttons
- **Timer Start/Stop (Pill Primary):** Full radius pill with luminous Mauve (`#cba6f7`) fill, deep dark high-contrast glyphs (`#11111b`), and a pulsing ambient rim glow when actively recording.
- **Secondary Actions:** Surface Container (`#313244`) base, 1px hairline border (`#45475a`), primary text (`#cdd6f4`). Softens to Surface High (`#45475a`) on hover.

### Chips & Filter Tags
- Fully rounded pills displaying task categories, billable flags, and project associations.
- Inactive: Bordered by `#45475a` with secondary text (`#bac2de`).
- Active: Tinted transparent fill (e.g., `rgba(137, 220, 235, 0.15)`) with Sky text (`#89dceb`) and an inset hairline rim.

### Input Fields & Search Bars
- Recessed Surface Container Lowest (`#11111b`) boxes with 1px border (`#45475a`).
- Focus state activates a Sky border ring (`#89dceb`) with a 2px diffuse outer feathering. Text defaults to clean monospace for duration values or sans-serif for task descriptions.

### Lists & Activity Rows
- Hover-activated table rows with instantaneous surface shift to Surface Container (`#313244`).
- Sub-pixel hairline divider (`#45475a`) running edge-to-edge.
- Columns align duration stamps using `JetBrains Mono` for vertical optical alignment.

### Cards & Module Panes
- Grounded in Surface Low (`#181825`) or Surface Container (`#313244`) with a 1px solid stroke (`#45475a`).
- Padded with `space-md` internally, utilizing minimal header margins to maximize visible data points.

### Keyboard Shortcut Badges (KBD)
- Distinct tactile badges displaying symbols (`⌘`, `⌥`, `↵`).
- Inset Surface Container Lowest (`#11111b`) background with a prominent top border highlight (`rgba(205, 214, 244, 0.1)`) and bottom shadow to evoke physical low-profile keycaps.

### Active Recording Strip
- A persistent, slim floating bar with high-blur glassmorphic background, embedded monospace ticker, immediate stop pill in Mauve (`#cba6f7`), and live sound/activity waveform.