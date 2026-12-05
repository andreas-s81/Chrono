# Capability Map: Chrono — V1

Status: approved (2026-12-05). Module ids and the interpretations below are fixed for V1.

Source designs: `spec/chrono_full_app_documentation_package.txt`, `spec/stitch_macos_personal_time_tracker/` (HTML prototype + screenshot).

Decisions already made:
- **V1 scope:** everything in the designs.
- **Persistence:** GRDB on SQLite.
- **Platform:** latest macOS only (macOS 27, Xcode 27, Swift 6.4), for personal use.
- **Spec shape:** this capability map, then one spec per module.

## Modules

| # | Module id | Responsibility | Depends on |
|---|---|---|---|
| 1 | `foundation` | Xcode project + local SwiftPM package layout, build/test/lint commands, shared conventions (code style, testing, boundaries) that every module spec inherits | — |
| 2 | `design-system` | Theme tokens for Obsidian Chrono (default) and Tokyo Night Storm; typography; shared components (cards, tag pills, keycaps, progress bars, stat tiles); runtime theme switching | foundation |
| 3 | `persistence` | GRDB schema and migrations (entries, tags, entry↔tag, settings, active session); repositories; WAL; range and aggregate queries | foundation |
| 4 | `app-shell` | Main window, `NavigationSplitView` sidebar and routing, menu-bar commands (File/Edit/Timer/Window), in-app keyboard shortcut map (⌘1–3, ⌘, ⌘E, ⌘N), toolbar, sidebar extension slots | design-system |
| 5 | `timer-core` | Drift-free timer engine (start/pause/resume/stop and commit), active session saved to the DB so it survives quit and crash, single running timer | persistence |
| 6 | `schedule` | Workweek days, weekly and daily targets, break reminders (20-20-20), overtime alerts, EventKit holiday ingestion; provides the `DailyTarget` service | persistence, app-shell |
| 7 | `tags` | Tag catalog CRUD: colour, default billable, budget, archive, reorder; hours per tag; sidebar "Active Tags" section | persistence, app-shell |
| 8 | `tracker` | Live Tracker & Today screen: hero clock, focus item and tag input (⌥T), KPI cards, today's log; manual entry ⌘N; entry editor | timer-core, schedule, tags, app-shell |
| 9 | `menu-bar` | `NSStatusItem` live ticker, popover idle and active states, global ⌥Space hotkey, "Open Full Window" | timer-core, schedule, design-system |
| 10 | `timeline` | Weekly 7-day grid with 15/30/60 m zoom, drag-to-create, inspector drawer, overlap detection, tag filters | tracker, tags |
| 11 | `analytics` | 7D/30D/90D/YTD ranges, focus distribution, category donut, 12-week heatmap, billable ratio (time-based), chart image export | persistence, tags, schedule, app-shell |
| 12 | `data-portability` | CSV (RFC 4180) and JSON export, automated snapshots with hourly/daily/weekly retention, snapshot verification, restore from file | persistence, app-shell |
| 13 | `command-palette` | ⌘K search across entries, tags and navigation destinations | tracker, tags, app-shell |

All arrows point toward lower-numbered modules. There are no cycles. The sidebar does not depend on `tags` or `schedule`: `app-shell` provides slots, and those modules fill them.

## Build Order

```
foundation
  → design-system, persistence           (parallel)
  → app-shell, timer-core                (parallel)
  → schedule, tags                       (parallel)
  → tracker, menu-bar                    ← M1: usable daily tracker
  → timeline, analytics, data-portability (parallel)
  → command-palette                      ← M2: complete V1
```

Module specs will be saved as `spec/SPEC-<module-id>.md`. Each one goes through specify → plan → tasks → implement, in the order above.

## Interpreting the designs (please confirm or correct)

1. **Pause stays inside one entry.** An entry keeps `start`/`end` wall-clock times. `durationSeconds` excludes paused time. The timeline block spans start→end.
2. **Tags and "projects" are the same entity.** A tag gets a UUID primary key and a unique name, so renaming a tag doesn't rewrite entries. The doc used `name` as the primary key.
3. **Billable is a yes/no flag per entry.** A new entry's default comes from its first tag's `isDefaultBillable`. *Changed 2026-12-05:* Chrono has **no money features**. The design's hourly rates (`$120/h`), currency and "Estimated Yield" are removed for good, not deferred.
4. **Sleep handling.** The timer counts wall-clock time while the Mac sleeps (it measures from the saved start time). Idle detection and auto-pause are not in V1.
5. **"Focus Sessions"** = the number of entries committed today.
6. **"Encrypted DB"** means FileVault only. No SQLCipher.
7. **Holidays** come from a holiday calendar on the Mac (EventKit, read-only). A holiday on a working day sets that day's target to 0.
8. **Backups** use the SQLite online backup API, then gzip. Verification runs `PRAGMA integrity_check` on the snapshot. Restore saves the current DB as a snapshot first.
9. **⌥Space global hotkey** can be changed in Settings. Registering it system-wide stops ⌥Space from typing a non-breaking space in other apps.
10. **Not built:** the prototype's "Interactive Prototype" bar, "Walkthrough Presets", fake macOS menu bar, and SCREEN_4 (the theme comparison is a design artifact, not an app screen). No network, sync, accounts or telemetry.
11. **Fonts:** bundle Hanken Grotesk and JetBrains Mono (both OFL-licensed), as in the prototype. Fall back to SF Pro and SF Mono.
