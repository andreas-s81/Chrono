# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

# Chrono

A macOS 27 time tracker (SwiftUI, Swift 6 language mode with complete strict concurrency, GRDB on SQLite). It is
for personal use, ad-hoc signed. GitHub Actions (`.github/workflows/`) runs the checks on every pull request (not on pushes to `main`), and pushing a `vX.Y.Z` tag publishes a DMG release (`scripts/make-dmg.sh`). User data stays on the Mac; the only network access
is a keyless public-holiday fetch from `nagerholidays.com` (`spec/SPEC-schedule.md` D15–D17).

Read `CONSTRAINTS.md` before writing code. Don't loosen a rule quietly to make a change pass: fix the code, or, if
the rule is wrong, change it openly and say so in the commit message.

- After edits: `make check-fast`. When a task is done: `make check-task`. Work goes through pull requests: CI runs
  the full checks (`make check-full`) on each PR, so there is no full check before every commit.
- Specs live in `spec/` (`SPEC-foundation.md` has the conventions and boundaries); the plan of a module in progress lives in `tasks/` (git-ignored, local only).
- A PostToolUse hook (`.claude/settings.json`) runs `make check-fast` after every Edit or Write to a code or
  config file in this repo: Swift, shell, Python, YAML, `Makefile`, entitlements, `.swift-format` and
  `CONSTRAINTS.md`. Docs and specs skip it.

## Commands

Run everything from the repo root.

| Command | What it does |
|---|---|
| `make bootstrap` / `make generate` | Install XcodeGen if missing, then generate `Chrono.xcodeproj` from `project.yml` |
| `make build` / `make run` | Debug build into `build/`, then open the app |
| `make release` | Release build (the only configuration with the hardened runtime) |
| `make test-unit` | `swift test` on `Packages/ChronoKit`, with coverage (on a Mac it includes the performance budgets) |
| `make test-perf` | Only the `*PerformanceTests` wall-clock budgets; CI turns them off, so they run on a Mac before every push |
| `make test-ui` | XCUITest smoke flows (`ChronoUITests`) through `xcodebuild` |
| `make lint` / `make format` | `swift format --strict` lint or in-place format, plus `scripts/check-boundaries.sh` (boundary rules) |
| `make coverage` | Per-target line coverage from the last `make test-unit` run |
| `make floor` | `scripts/floor_guard.py`: diff-scoped check for suppressions, stubs, skipped tests, weaker compiler settings, entitlements, secrets |
| `make install-hooks` | A git pre-push hook (`scripts/pre-push.sh`) that runs `make test-perf` when a push updates a branch (pushing only tags skips it); install it on every clone |

Run a single suite or test (Swift Testing; `--filter` takes a regex over `Target.Suite/test`):

```
swift test --package-path Packages/ChronoKit --filter ChronoDataTests.EntryStoreContractTests
swift test --package-path Packages/ChronoKit --filter 'EntryStoreContractTests/insertedEntryReadsBack'
```

`Chrono.xcodeproj` is generated and git-ignored: change `project.yml`, never the project.

## Architecture

All real code lives in the local SwiftPM package `Packages/ChronoKit`. The `App/` target is wiring only:
`AppDelegate` runs `Startup.open`, which opens the on-disk database (`Application Support/Chrono/chrono.sqlite`)
or an in-memory one, and `ChronoApp` injects the resulting `Stores` into the SwiftUI environment. Two outside
entry points live there too, as thin adapters over `ChronoCore`'s `AutomationCommands`: the App Intents in
`App/Intents/` (they must be in the app target for Shortcuts to find them) and the `chrono://` URL scheme
(`App/Info.plist`, handled in `AppDelegate`).

Dependencies point one way. `scripts/check-boundaries.sh` enforces the import rules.

```
ChronoCore  ←  ChronoData, ChronoSystem
ChronoCore, ChronoDesign  ←  ChronoFeatures
App  →  ChronoFeatures, ChronoData, ChronoSystem, ChronoDesign
```

- **ChronoCore**: the pure domain: models, store protocols (`EntryStore`, `TagStore`, `ActiveSessionStore`,
  `SettingsStore`, grouped in `Stores`), `TimeSource`, and the in-memory fakes and preview fixtures in `Fakes/`.
  It imports no SwiftUI, AppKit or GRDB.
- **ChronoData**: GRDB implementations of the store protocols, `AppDatabase` and the single migrator in
  `Migrations/`. Migrations are append-only (`"v1"`, `"v2"`, …). Never edit one that has already run.
- **ChronoFeatures**: `@MainActor @Observable` view models and SwiftUI screens, one folder per module id. It
  talks to `ChronoCore` protocols only, so view models are tested with the fakes.
- **ChronoDesign** and **ChronoSystem**: theme tokens and components, and macOS adapters (notifications,
  global hotkey, status item and panel, idle time, unlock and wake, day change, and the public-holiday client).

Cross-cutting rules: inject time through `TimeSource` (never `Date.now`/`Date()` outside `TimeSource.swift`),
inject `Calendar` too, use no singletons, no `DispatchQueue`, and no colours outside `ChronoDesign`.
Every module also follows the Non-Functional Requirements in `spec/SPEC-foundation.md`: clean code limits, no magic
numbers or strings (design tokens, named constants, typed identifiers, String Catalogs), view models without SwiftUI,
Observation only, `TimelineView` for ticking clocks.

Testing patterns:
- Store contract tests in `ChronoDataTests` are parameterized over `StoreKind` (`.grdb` and `.inMemory`), so
  every behaviour is proven on both the GRDB store and the fake. Shared helpers and the fixed
  `Date.testReference` live in `Tests/ChronoDataTests/Support/StoreKind.swift`.
- UI tests launch the app with `-ChronoInMemoryStore YES` (parsed by `AppConfiguration`), so they never touch
  real data, and with `-ChronoClockStart` (`AppLaunch.clockStart`), so the app's clock starts on the same Wednesday
  morning every run and runs on from there: a flow never needs to guess the weekday or the time of day. macOS may
  ask to grant Accessibility access to `ChronoUITests-Runner`.
- Async tests never rely on how tasks interleave (`spec/SPEC-foundation.md` Testing Strategy, Concurrency): step
  polling loops with `ManualSleep`, hold a first call at a gate to test a second one, and wait with `eventually`
  only for states that stay.
- Wall-clock budgets go in a `*PerformanceTests` suite with `.measuredOnAMac`; run `make test-perf` before you
  push or open a pull request.

## Workflow

V1 is split into 14 modules (`spec/capability-map.md`, with the build order). Each module goes through
spec → plan → tasks → implement. The module in progress has `tasks/plan.md` and `tasks/todo.md`: local scratch
notes that git ignores; delete them when the module is finished. Module specs (`spec/SPEC-<module>.md`) inherit the foundation conventions
and record only where they differ. Update a spec before you change agreed behaviour, and keep each change within
one module.

A spec describes what is true now, not how it got there: edit the text in place, with no revision notes, dates
of change or commit hashes (git has the history). Keep the reason for a decision in its Decisions table.

Ask before you add a SwiftPM dependency or a Homebrew tool, change entitlements or sandbox settings, change a
module boundary, or change the data location or the export format.
