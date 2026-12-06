# Capability Map: Chrono — V1

Status: approved (2026-12-05). Revised 2026-12-05 for the per-screen designs (see "Revision 2026-12-05" below). Module ids are fixed for V1.

## Design sources

All in `spec/stitch_macos_personal_time_tracker/`. Where sources disagree, the order below decides: a per-screen design beats the walkthrough prototype, which beats the documents.

| Source | What it is | Used by |
|---|---|---|
| `chrono_active_tracker_today/`, `chrono_active_tracker_today_tokyo_night/` | Live Tracker & Today, both themes (`code.html` + `screen.png`) | design-system, app-shell, tracker |
| `chrono_menu_bar_popover_idle_state/`, `chrono_menu_bar_quick_timer_popover/` | Menu bar popover, idle and recording | menu-bar |
| `chrono_weekly_timeline/` | Weekly timeline, inspector, manual entry sheet | timeline |
| `chrono_analytics_insights/` | Analytics & Productivity Ledger | analytics |
| `chrono_tags_lightweight_projects/` | Projects & Tags grid, table and create sheet | tags |
| `chrono_schedule_workweek_settings/` | Schedule & Workweek settings | schedule |
| `chrono_backup_export_data/` | Backup & Export | data-portability |
| `chrono_interactive_walkthrough_demo/` | The original all-in-one prototype (was `code.html`/`screen.png` at the folder root) | design-system (token matrix), app-shell |
| `chrono_app_icon/` | App icon (Obsidian; the only one shipped) | design-system |
| `restyle_this_native_macos_app_icon_into_the_tokyo_night_storm_color_palette/` | Tokyo Night icon variant | reference only, not shipped (design-system resolved decision 5) |
| `obsidian_chrono/DESIGN.md`, `tokyo_night_chrono/DESIGN.md`, `catppuccin_chrono/DESIGN.md` | Generated design-system notes for each theme. For Catppuccin Mocha it is also the colour source: that theme has no screens or token matrix (design-system resolved decision 6) | design-system (component styling only, see interpretation 15) |
| `chrono_obsidian_vs_tokyo_night_comparison/` | Theme comparison (SCREEN_4) | reference only, not built |
| `chrono_full_app_documentation_package.txt` (also at `spec/`), `…_macos_golden_gate.md` | Product document: screens, tokens, shortcut map, schema, export formats | all |
| `chrono_swiftui_architecture_guide.md`, `…_macos_golden_gate.md` | Architecture guide | foundation (see interpretation 12) |

Decisions already made:
- **V1 scope:** everything in the designs, including the per-screen designs added on 2026-12-05, except what the interpretations below exclude.
- **Persistence:** GRDB on SQLite.
- **Platform:** latest macOS only (macOS 27, Xcode 27, Swift 6.4), for personal use.
- **Spec shape:** this capability map, then one spec per module. Every module inherits `SPEC-foundation.md`, including its Non-Functional Requirements.

## Modules

| # | Module id | Responsibility | Depends on |
|---|---|---|---|
| 1 | `foundation` | Xcode project + local SwiftPM package layout, build/test/lint commands, shared conventions and **non-functional requirements** (clean code, no magic values, architecture, quality attributes) that every module spec inherits | — |
| 2 | `design-system` | Theme tokens for Obsidian Chrono (default), Tokyo Night Storm and Catppuccin Mocha; typography; shared components (cards, tag pills, keycaps, progress bars and rings, stat tiles, search field, pill buttons); runtime theme switching; **app icon** | foundation |
| 3 | `persistence` | GRDB schema and migrations (entries, tags, entry↔tag, settings, active session); repositories; WAL; range and aggregate queries | foundation |
| 4 | `app-shell` | Main window, `NavigationSplitView` sidebar (Workspace, Projects & Tags, Preferences) and routing, toolbar (today's date, ⌘K search field, ⌥Space hint), menu-bar commands (File/Edit/View/Timer/Window), in-app keyboard shortcut map (⌘1–4, ⌘, ⌘E, ⌘N), sidebar extension slots | design-system |
| 5 | `timer-core` | Drift-free timer engine (start/pause/resume/stop and commit, discard, resume a past entry as a new session), every pause stored with the session and the committed entry, active session saved to the DB so it survives quit and crash, single running timer | persistence |
| 6 | `schedule` | Workweek days with per-day hours, weekly target with presets (35/37.5/40/45 h), even or flexible daily distribution, core focus window, lunch deduction rule, micro-break rhythms (Standard 50/10, Pomodoro 25/5, Deep Sprint 90/20), **idle threshold prompt**, public holidays from an API (cached) with country and region choice and "adjust weekly quota", upcoming observed days, capacity summary; provides the `DailyTarget` service and fills the sidebar footer ("Focus Target") | persistence, app-shell |
| 7 | `tags` | Tag catalog CRUD: colour, short code, description, type (e.g. Personal, Ops, Health), weekly target hours, archive, reorder; weekly progress and all-time totals; grid and table views with filter; create sheet with live preview (⌘T); "Start" a timer from a tag; sidebar "Projects & Tags" section with hours per tag | persistence, app-shell |
| 8 | `tracker` | Live Tracker & Today screen: hero clock, focus item and tag input (⌥T), Pause / Log Entry, KPI cards (logged today vs yesterday, focus sessions with average, daily target ring), today's log grouped into day blocks with subtotals and All/tag filters, resume-entry, shortcut hint bar; manual entry ⌘N; entry editor with a pause list (add, edit, delete, using timer-core's rules) | timer-core, schedule, tags, app-shell |
| 9 | `menu-bar` | Status item and panel (not `MenuBarExtra`: `SPEC-menu-bar.md` D1) with live ticker label, popover idle state (Start ↵, today's focus) and recording state (clock, title edit, Pause, Stop, Discard, today's focus, Open Full Window, Settings), global ⌥Space hotkey | timer-core, schedule, design-system, tracker (reuses its timer commands, 2026-12-06) |
| 10 | `timeline` | Day / Week / Month views with date navigation and Today; weekly 7-day grid with 15/30/60 m zoom, collapsed weekend, live block, drag-to-create ("Log Time"), inspector drawer (edit, duplicate, pause list with add, edit, delete), overlap detection, tag legend and filters, weekly metrics vs target, daily breakdown, quick-add presets, New Manual Entry sheet | tracker, tags, schedule, app-shell |
| 11 | `analytics` | 7D/30D/90D/YTD ranges; total tracked with change vs previous period, daily average vs goal, peak focus window, consistency score; daily focus trend vs target; category donut; 12-week heatmap with current streak; report export (CSV, PDF, copy JSON) and chart image export | persistence, tags, schedule, app-shell (reuses `ChronoCore/Timeline` helpers, 2026-12-06) |
| 12 | `data-portability` | Automated snapshots (hourly, daily, weekly or on quit) to a chosen folder, retention by count and age, snapshot history with size and kind, run-now, verification, restore from file; portable export as JSON, CSV (RFC 4180), SQLite copy or Markdown daily notes, with date range and include options | persistence, app-shell |
| 13 | `command-palette` | ⌘K (and the toolbar search field) search across entries, tags and navigation destinations | tracker, tags, app-shell |

All arrows point toward lower-numbered modules. There are no cycles. The sidebar does not depend on `tags` or `schedule`: `app-shell` provides slots, and those modules fill them.

## Build Order

```
foundation                               ✔ done
  → design-system, persistence           ✔ done
  → app-shell, timer-core                ✔ done
  → schedule, tags                       ✔ done (schedule: UI flows not yet run, 2026-12-06)
  → tracker, menu-bar                    ✔ built (UI flows not yet run, 2026-12-06)   ← M1: usable daily tracker
  → timeline, analytics, data-portability ✔ built (parallel; UI flows not yet run, 2026-12-06)
  → command-palette                      ← M2: complete V1 — all 13 built 2026-12-06; UI flows not yet run (locked screen)
```

The design-system and app-shell revisions come before `timer-core`, so later modules build on the new chrome and components.

Module specs are saved as `spec/SPEC-<module-id>.md`. Each one goes through specify → plan → tasks → implement, in the order above.

## Interpreting the designs

Items marked *(proposed)* are new with the 2026-12-05 revision and get confirmed or corrected in the owning module's spec.

1. **Pause stays inside one entry.** An entry keeps `start`/`end` wall-clock times. `durationSeconds` excludes paused time. The timeline block spans start→end. *Revised 2026-12-05 (timer-core D10):* each pause is stored with the entry (start, end, kind `manual` or `idle`). *(proposed)* `timeline` shows pauses as gaps inside the block, and `data-portability`'s "Include Break & Idle Logs" exports them.
2. **Tags and "projects" are the same entity.** A tag gets a UUID primary key and a unique name, so renaming a tag doesn't rewrite entries. The doc used `name` as the primary key. The new tags screen calls them "project buckets"; still one entity.
3. **No billable flag and no money.** *Changed 2026-12-05:* Chrono has **no money features**. The design's hourly rates (`$120/h`, "Attach freelance hourly rates"), currency and "Estimated Yield" are removed for good, not deferred. *Changed again 2026-12-05 (timer-core review):* the **billable flag is removed too**: no per-entry billable flag, no tag default billable, no "Billable" filter on the tracker, no "Billable" column on the tags screen, and no billable ratio in analytics. Migration `"v2"` (`SPEC-timer-core.md`) drops the v1 columns.
4. **Sleep and idle** *(confirmed by `schedule`)*. The timer counts wall-clock time while the Mac sleeps (it measures from the saved start time). *Revised 2026-12-05:* **idle detection is in V1** (schedule screen, "System Idle Threshold", default 5 min). When the Mac has been idle longer than the threshold while a timer runs, Chrono asks on return whether to keep, discard or split off the idle time. It never changes an entry without asking. Auto-pause is not in V1.
5. **"Focus Sessions"** = the number of entries committed today; "Avg" = their mean active duration.
6. **"Encrypted DB"** means FileVault only. No SQLCipher.
7. **Holidays** *(revised 2026-12-05)* come from the public Nager.Date API for the chosen country and region, fetched only on D17's triggers in `SPEC-schedule.md` and cached in the database; not from the Mac's calendars. A holiday on a working day sets that day's target to 0 when "Adjust weekly quota for holidays" is on. **Overtime alerts are not built** (decided 2026-12-05).
8. **Backups** use the SQLite online backup API, then gzip. Verification runs `PRAGMA integrity_check` on the snapshot. Restore saves the current DB as a snapshot first. *Revised 2026-12-05:* the backup screen's frequency and count-based retention ("Keep last 30 snapshots", "Auto-prune older than 90 days") replace the document's hourly/daily/weekly retention table.
9. **⌥Space global hotkey** can be changed in Settings. Registering it system-wide stops ⌥Space from typing a non-breaking space in other apps. The new screens' "⌘Space quick start" hint is shown as ⌥Space: ⌘Space is Spotlight.
10. **Not built:** the prototype's "Interactive Prototype" bar, "Walkthrough Presets", the fake macOS menu bar and its "Workspaces" sidebar with ⌥1–⌥3 (popover screens), the "Chrono Dashboard" mock behind the popovers, SCREEN_4 (the theme comparison), the user avatar, "Cloud Sync: Realtime", "Encrypted Cloud Sync", "Recovery Key", "Local NAS / WebDAV", the holiday "Calendar Subscription URL", the analytics "Top 2%" percentile, and the per-tag "Start ⌘1…⌘5" shortcuts (they clash with route shortcuts). No network, sync, accounts or telemetry, except the public-holiday fetch (interpretation 7, foundation resolved decision 8).
11. **Fonts:** bundle Hanken Grotesk and JetBrains Mono (both OFL-licensed), as in the prototype. Fall back to SF Pro and SF Mono.
12. **Architecture guides:** the "Golden Gate" variants (macOS 16+, SwiftData, a Settings scene) are not adopted where they conflict with built decisions: macOS 27, GRDB, and ⌘, opening Schedule & Workweek in the main window. Adopted from them: `MenuBarExtra(.window)` for the menu bar, `@Entry` environment keys, `TimelineView` for ticking clocks, `Transferable` exports.
13. **Export format version:** the Golden Gate document shows JSON `"version": "2.0"` and a `https://chrono.app/schema/…` URL. Chrono's own export format starts at version `1` and carries no URL (Chrono has no domain). Changing the format version is Ask first.
14. **Lunch deduction** *(confirmed by `schedule`; the commit sheet itself is `tracker`'s)* ("Deduct 45m after 5.0 continuous hours") is a schedule rule applied when a session is committed: if the session ran longer than the threshold without a pause of at least the deduction length, the commit sheet proposes the deduction, and the user confirms. It never applies silently.
15. **Theme `DESIGN.md` files** are generated notes whose colour sets disagree with the screens and the token matrix (e.g. Tokyo Night canvas `#1a1b26`, an orange `active-timer` `#ff9e64` that no screen uses). Tokens stay as in `SPEC-design-system.md`, except Catppuccin Mocha, whose `DESIGN.md` prose is its colour source (design-system resolved decision 6). Only their component styling is adopted where the screens agree: pill-shaped primary buttons, recessed input wells, keycaps with a top highlight.
16. **Daily Breakdown "⌥± adjust"** *(confirmed by `schedule`, which stores the override; the control is `timeline`'s)* on the timeline changes that day's **target** for the week shown (an override stored by `schedule`), not the logged time. Quick presets (`+45m Review`, …) create a manual entry of that length on the selected day, ending now or at the end of the last entry.

## Revision 2026-12-05

New per-screen designs, theme notes, app icons and "Golden Gate" document variants arrived. Decided with you on 2026-12-05:
- **Adopt the new screens' features into V1** (scope grew for schedule, tags, tracker, menu-bar, timeline, analytics, data-portability), except money, cloud sync and the other items in interpretation 10.
- **app-shell follows the new chrome:** Workspace has Timer, Timeline and Analytics; Projects & Tags becomes a sidebar section whose header opens the tags screen; a Preferences section holds Settings (⌘,) and Backup & Export (⌘E); the toolbar gets today's date, a ⌘K search field and the ⌥Space hint. See `SPEC-app-shell.md`.
- **menu-bar plans on `MenuBarExtra`** (foundation decision 5).
- **Non-functional requirements** added to `SPEC-foundation.md`.
