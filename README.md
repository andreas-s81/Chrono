# Chrono

A time tracker for macOS, built with SwiftUI. It is a personal project: your data stays on your Mac, and the app is
ad-hoc signed, so there is no Apple Developer account, no App Store build and no sync.

Chrono runs on **macOS 27** on Apple silicon. Building it needs **Xcode 27** (Swift 6 language mode, complete
strict concurrency).

## Install

With [Homebrew](https://brew.sh), from the [tap](https://github.com/andreas-s81/homebrew-tap):

```sh
brew install --cask andreas-s81/tap/chrono
```

Installing by fully qualified name trusts only that cask. Homebrew requires explicit trust for non-official taps
([Tap Trust](https://docs.brew.sh/Tap-Trust)). To install by short name instead, run `brew tap andreas-s81/tap`
and `brew trust --cask andreas-s81/tap/chrono`. In a `Brewfile`:

```ruby
tap "andreas-s81/tap"
cask "chrono"
```

Chrono is ad-hoc signed and not notarized. Homebrew keeps the quarantine flag, so macOS blocks the first launch.
Choose **Open Anyway** in System Settings → Privacy & Security, or run the `xattr` command the install prints.

Without Homebrew, download the DMG of the latest [release](https://github.com/andreas-s81/Chrono/releases) and drag
Chrono to Applications. Pushing a `vX.Y.Z` tag publishes a release with a DMG (`.github/workflows/release.yml`).

## What it does

- **Timer** with start, pause, resume and stop. Time is measured from the saved start time, so it does not drift
  and it survives sleep, quit and crash. Pauses are stored with each entry.
- **Menu bar** status item with a live ticker and a quick-timer panel, plus a global **⌥Space** hotkey.
- **Timeline** with Day, Week and Month views, drag-to-create, an inspector, and no overlaps: saving an entry trims the ones it covers.
- **Analytics** over 7D, 30D, 90D and YTD: totals, daily trend against your goal, a category donut, a 12-week
  heatmap and your streak. Export as CSV, PDF or JSON.
- **Projects & Tags** with colours, weekly targets, archive and reorder. Tags and projects are one thing.
- **Schedule & Workweek**: workdays, weekly target, core focus window, lunch deduction, micro-break rhythms, an idle
  prompt, and public holidays.
- **Backup & Export**: automatic snapshots with retention, restore, and export as JSON, CSV, SQLite or Markdown.
- **Command palette** (⌘K) over entries, tags and screens.
- Three themes, **Obsidian** (default), **Tokyo Night Storm** and **Catppuccin Mocha**, switchable at runtime.

| Shortcut | Action |
|---|---|
| ⌘1 / ⌘2 / ⌘3 / ⌘4 | Timer / Timeline / Analytics / Projects & Tags |
| ⌘, / ⌘E | Schedule & Workweek / Backup & Export |
| ⌘N / ⌘T | New log entry / new tag |
| ⌘K | Command palette |
| ⌥Space | Quick start from anywhere (global; can be changed) |

## Privacy

There are no accounts, telemetry or cloud features. The database lives in
`~/Library/Application Support/Chrono/chrono.sqlite`. The only network call is a keyless fetch of public holidays
from `nagerholidays.com`. It runs when you open the country picker, save a country or press Refresh, and about once
a day at launch if the cache is missing the current or next year. Nothing is fetched until you choose a country.
Results are cached in the database.

## Building from source

```sh
make bootstrap   # installs XcodeGen if missing, then generates Chrono.xcodeproj
make run         # Debug build into build/, then opens the app
```

`Chrono.xcodeproj` is generated from `project.yml` and git-ignored. Change `project.yml`, never the project.

Other commands (run from the repo root):

| Command | What it does |
|---|---|
| `make release` | Release build (the only configuration with the hardened runtime) |
| `make test-unit` | Unit tests of the `ChronoKit` package, with coverage |
| `make test-ui` | XCUITest smoke flows (macOS may ask to grant Accessibility access to `ChronoUITests-Runner`) |
| `make lint` / `make format` | `swift format` lint or in-place format, plus the import-boundary check |
| `make coverage` | Per-target line coverage from the last `make test-unit` run |
| `make floor` | Diff-scoped guard against silenced checks, stubs, skipped tests, weaker compiler settings and secrets |
| `make gallery` | Render the design gallery and shell in every theme to `build/gallery/` |

Checks come in three stages: `make check-fast` after each edit, `make check-task` when a task is done, and
`make check-full` (the same steps plus the Release build). GitHub Actions runs `check-full` on every pull request
(`.github/workflows/ci.yml`); it does not run on pushes to `main`, and no full check is needed before each commit.

## Architecture

All real code is in the local SwiftPM package `Packages/ChronoKit`. `App/` is wiring only. The only dependency is
[GRDB](https://github.com/groue/GRDB.swift) on SQLite.

```
ChronoCore  ←  ChronoData, ChronoSystem
ChronoCore, ChronoDesign  ←  ChronoFeatures
App  →  ChronoFeatures, ChronoData, ChronoSystem, ChronoDesign
```

| Target | Contents |
|---|---|
| `ChronoCore` | Pure domain: models, store protocols, `TimeSource`, in-memory fakes. No SwiftUI, AppKit or GRDB. |
| `ChronoData` | GRDB stores, `AppDatabase`, append-only migrations (`"v1"`, `"v2"`, …). |
| `ChronoSystem` | macOS adapters: status item, global hotkey, idle detection, notifications, the holiday client. |
| `ChronoDesign` | Theme tokens, typography, bundled fonts and shared components. |
| `ChronoFeatures` | `@MainActor @Observable` view models and SwiftUI screens, one folder per module. |

Time and the calendar are injected, there are no singletons, and colours live only in `ChronoDesign`. Store contract
tests run against both the GRDB stores and the in-memory fakes, so each behaviour is proven on both. UI tests launch
the app with `-ChronoInMemoryStore YES` and never touch real data.

## Project layout

| Path | What is in it |
|---|---|
| `spec/` | The capability map, one `SPEC-<module>.md` per module, and the design sources |
| `tasks/` | Git-ignored scratch notes: the `plan.md` and `todo.md` of the module in progress, deleted when it is done |
| `CONSTRAINTS.md` | The automated quality rules, with their reasons |
| `CLAUDE.md` | Guidance for Claude Code working in this repo |
| `scripts/` | The floor guard, the boundary check and the coverage report |

## Status

All 13 V1 modules are built and their XCUITest flows pass (see `spec/capability-map.md` for the list and build
order). What no test can reach, such as a restore on real data or the global hotkey from another app, is listed under
"Unverified" in each module's spec.

Work follows spec → plan → tasks → implement, one module at a time. Read `spec/SPEC-foundation.md` for the
conventions and `CONSTRAINTS.md` before changing code.
