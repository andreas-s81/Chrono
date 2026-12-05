# Spec: foundation — V1

Status: implemented (2026-12-05)
Module id: `foundation` (see `spec/capability-map.md`). Depends on: —

## Objective

Set up a Chrono project that builds, tests and lints from one command each, so that every later module only adds code and never reworks the structure. This spec also defines the **project-wide conventions** (tech stack, layout, code style, testing, boundaries). Every other `SPEC-<module>.md` inherits them and only records where it differs.

User: the developer (you, plus agents working on the repo). Done looks like this: a fresh clone runs `make bootstrap && make test` green and launches an empty, sandboxed Chrono window.

## Tech Stack

| Concern | Choice |
|---|---|
| OS target | macOS 27.0 (deployment target = latest; no back-deployment) |
| Toolchain | Xcode 27.2, Swift 6.4, **Swift 6 language mode, strict concurrency = complete** |
| UI | SwiftUI first. AppKit only where SwiftUI can't do the job (`NSStatusItem`, `NSPopover`, global hotkey, window activation) |
| State | Observation (`@Observable`), `@MainActor` view models, dependencies injected through initializers and `Environment` |
| Persistence | GRDB.swift 7.x (SwiftPM; exact version pinned in `Package.resolved`) on SQLite with WAL |
| Project generation | XcodeGen (`project.yml` is the source of truth; `Chrono.xcodeproj` is generated and git-ignored) |
| Formatting / lint | `swift format` 6.4, which ships with the toolchain; config in `.swift-format` |
| Unit tests | Swift Testing (`import Testing`) |
| UI smoke tests | XCTest / XCUITest (app target only) |
| Logging | `os.Logger`, subsystem = bundle id, one category per module id |
| System integrations | EventKit (holidays), UserNotifications (breaks and overtime), Carbon `RegisterEventHotKey` (global ⌥Space) |

GRDB is the only third-party runtime dependency. XcodeGen is a dev-time tool, not linked into the app.

## Commands

All commands run from the repo root and are wrapped in a `Makefile`:

```
make bootstrap   # brew install xcodegen (if missing) && xcodegen generate
make generate    # xcodegen generate
make build       # xcodebuild -project Chrono.xcodeproj -scheme Chrono -configuration Debug -destination 'platform=macOS' -derivedDataPath build build
make run         # make build && open build/Build/Products/Debug/Chrono.app
make release     # same as build with -configuration Release (hardened runtime on)
make test        # make test-unit && make test-ui
make test-unit   # swift test --package-path Packages/ChronoKit --enable-code-coverage
make test-ui     # xcodebuild test -project Chrono.xcodeproj -scheme Chrono -destination 'platform=macOS' -derivedDataPath build -only-testing:ChronoUITests
make lint        # swift format lint --strict over App, AppUITests and ChronoKit Package.swift/Sources/Tests (not .build)
                 #   + scripts/check-boundaries.sh
make format      # swift format --in-place over the same paths
make coverage    # scripts/coverage.sh: line coverage for ChronoCore and ChronoData from the test-unit run
make clean       # rm -rf build Packages/ChronoKit/.build
```

## Project Structure

```
chrono/
├── Makefile
├── project.yml                    → XcodeGen definition: targets, settings, entitlements, signing
├── .swift-format                  → formatter / linter rules
├── .gitignore                     → build/, .build/, *.xcodeproj, xcuserdata/, .DS_Store
├── scripts/                       → check-boundaries.sh, coverage.sh (called by make)
├── App/                           → THIN app target: @main, scene declarations, dependency wiring only
│   ├── ChronoApp.swift
│   ├── AppDelegate.swift          → NSApplicationDelegate (status item lifecycle, termination checkpoint)
│   ├── Chrono.entitlements
│   ├── (Info.plist is generated from INFOPLIST_KEY_* settings in project.yml)
│   └── Resources/                 → Assets.xcassets (app icon), Fonts/ (added by design-system)
├── AppUITests/                    → XCUITest smoke flows (launch, start/pause/commit, navigation)
├── Packages/ChronoKit/            → local SwiftPM package holding all real code
│   ├── Package.swift
│   ├── Sources/
│   │   ├── ChronoCore/            → pure Swift domain: models, repository PROTOCOLS, timer engine,
│   │   │                            schedule rules, analytics math, CSV/JSON encoders. No UI, no GRDB.
│   │   ├── ChronoData/            → GRDB: migrations, records, repository implementations, backups
│   │   ├── ChronoSystem/          → macOS adapters behind ChronoCore protocols: EventKit, notifications,
│   │   │                            global hotkey, status item
│   │   ├── ChronoDesign/          → theme tokens, typography, fonts, shared components
│   │   └── ChronoFeatures/        → SwiftUI screens and view models, one folder per module id:
│   │                                Shell/, Tracker/, MenuBar/, Timeline/, Analytics/, Tags/,
│   │                                Schedule/, Portability/, CommandPalette/
│   └── Tests/
│       ├── ChronoCoreTests/
│       ├── ChronoDataTests/
│       └── ChronoFeaturesTests/   → view-model tests (no rendering)
└── spec/                          → capability map, module specs, design sources
    tasks/                         → plan.md / todo.md per module (created in the Plan phase)
```

**Target dependency rule:** arrows point one way only.

```
ChronoCore  ←  ChronoData
ChronoCore  ←  ChronoSystem
ChronoCore, ChronoDesign  ←  ChronoFeatures
App  →  ChronoFeatures, ChronoData, ChronoSystem   (wires concrete implementations into protocols)
```

`ChronoFeatures` never imports GRDB, EventKit or Carbon. It talks to protocols defined in `ChronoCore`, which keeps every view model testable with in-memory fakes.

**Where each module lives:**

| Module id | Code lives in |
|---|---|
| design-system | ChronoDesign |
| persistence | ChronoCore (protocols, models) + ChronoData |
| app-shell | ChronoFeatures/Shell + App |
| timer-core | ChronoCore/Timer (+ ChronoData active-session store) |
| schedule | ChronoCore/Schedule + ChronoSystem (EventKit, notifications) + ChronoFeatures/Schedule |
| tags | ChronoFeatures/Tags (+ repository in ChronoData) |
| tracker | ChronoFeatures/Tracker |
| menu-bar | ChronoFeatures/MenuBar + ChronoSystem (status item, hotkey) |
| timeline | ChronoCore/Timeline (layout, overlap math) + ChronoFeatures/Timeline |
| analytics | ChronoCore/Analytics + ChronoFeatures/Analytics |
| data-portability | ChronoCore/Export + ChronoData/Backup + ChronoFeatures/Portability |
| command-palette | ChronoCore/Search + ChronoFeatures/CommandPalette |

## Code Style

```swift
import Foundation
import Observation

/// Time is always injected. No call site reads `Date.now` directly.
public protocol TimeSource: Sendable {
    var now: Date { get }
}

@MainActor
@Observable
public final class TodayViewModel {
    public private(set) var entries: [TimeEntry] = []
    public private(set) var loggedToday: Duration = .zero

    private let entryStore: any EntryStore      // protocol from ChronoCore
    private let time: any TimeSource
    private let calendar: Calendar

    public init(entryStore: any EntryStore, time: any TimeSource, calendar: Calendar = .autoupdatingCurrent) {
        self.entryStore = entryStore
        self.time = time
        self.calendar = calendar
    }

    public func reload() async throws {
        let day = calendar.dateInterval(of: .day, for: time.now)!  // day intervals always exist for Gregorian
        entries = try await entryStore.entries(in: day)
        loggedToday = entries.reduce(.zero) { $0 + $1.activeDuration }
    }
}
```

Conventions:
- **Naming.** Types `UpperCamelCase`, members `lowerCamelCase`, protocols name a role (`EntryStore`, `HolidayProvider`). Files are named after their primary type. View models end in `ViewModel` and views end in `View`.
- **Time.** Durations use `Duration` in the domain and integer seconds (`INTEGER`) in SQLite. Timestamps are stored in UTC and shown in the user's time zone. `TimeSource` and `Calendar` are always injected.
- **Concurrency.** Views and view models are `@MainActor`. Database work goes through GRDB's async APIs. Don't use `DispatchQueue` in new code or `@unchecked Sendable` without a comment explaining why it is safe.
- **Errors.** Use typed domain errors (`enum EntryError: Error`). Show user-facing failures as an alert or inline message, never a silent `try?` on writes. `try?` is allowed only for best-effort reads, and it needs a comment.
- **No singletons** or global mutable state. `ChronoApp` builds the dependency graph once and injects it.
- **Styling.** Feature views use `ChronoDesign` tokens only. No hex literals or `Color(red:…)` outside `ChronoDesign`.
- **Previews.** Every screen-level view has a `#Preview` that uses in-memory fixtures from `ChronoCore` (`.preview` fakes).
- **Formatting.** `swift format` decides. 4-space indent, 120-column lines.
- **Accessibility.** Every interactive control has an accessibility label. The keyboard shortcuts in the design map are declared through `.keyboardShortcut`, so they appear in menus.

## Testing Strategy

| Level | Framework | Location | Covers |
|---|---|---|---|
| Unit | Swift Testing | `Tests/ChronoCoreTests` | Timer maths, schedule and target rules, analytics aggregation, timeline layout and overlap, CSV/JSON encoding, search ranking |
| Integration | Swift Testing + GRDB in-memory `DatabaseQueue` | `Tests/ChronoDataTests` | Migrations from an empty DB and from every previous schema version, repositories, backup/verify/restore with temp dirs |
| View model | Swift Testing + fakes | `Tests/ChronoFeaturesTests` | Screen state, user intents, error paths, with no rendering |
| UI smoke | XCUITest | `AppUITests/` | ≤ 10 flows: launch, navigation ⌘1–3, start → pause → commit, manual entry, export. Launches with `-ChronoInMemoryStore YES` so it never touches real data |

- **Coverage:** ≥ 80 % line coverage for `ChronoCore` and `ChronoData` (`make coverage`). There's no numeric target for views, but every screen must have a preview.
- **Determinism:** no real clock, calendar, locale or file system in unit tests. Inject `TimeSource`, a fixed `Calendar` (`en_US_POSIX`, a fixed time zone) and temp directories.
- **TDD:** domain logic and bug fixes start with a failing test.
- `make lint test` must be green before every commit.

## Boundaries

- **Always:**
  - Run `make lint test` before committing.
  - Keep `App/` limited to wiring.
  - Inject time, calendar and stores.
  - Add a new migration for every schema change.
  - Use design tokens.
  - Give UI tests an in-memory store.
  - Update the module spec before changing agreed behaviour.
  - Keep work inside one module per change.
- **Ask first:**
  - Adding any SwiftPM dependency or Homebrew tool.
  - Changing entitlements or sandbox settings.
  - Changing module boundaries, target dependency rules or the capability map.
  - Altering a migration that has already run on your real data.
  - Changing the on-disk data location or the export format version.
- **Never:**
  - Make network calls or add telemetry or analytics SDKs.
  - Commit `Chrono.xcodeproj`, `build/`, `.build/` or real user data.
  - Disable the sandbox (any configuration), or the hardened runtime in Release.
  - Delete or overwrite the user's database without first taking a snapshot.
  - Skip, disable or weaken a test to get to green.
  - Put feature logic in `App/`.
  - Read `Date.now` directly outside `SystemTimeSource`.

## Success Criteria

1. From a clean clone, `make bootstrap && make build` succeeds with **zero warnings**. The package and app target build in Swift 6 mode with complete strict concurrency, and warnings are treated as errors.
2. `make test-unit` runs at least one passing test in each of `ChronoCoreTests`, `ChronoDataTests` and `ChronoFeaturesTests`. The `ChronoDataTests` test opens an in-memory GRDB `DatabaseQueue`, which proves GRDB resolves and links.
3. `make test-ui` launches the app and asserts that the main window exists with title "Chrono".
4. `make lint` exits 0.
5. `make run` opens a window titled "Chrono" that shows a placeholder `NavigationSplitView` with no sidebar items yet.
6. `codesign -d --entitlements - build/Build/Products/Debug/Chrono.app` shows `com.apple.security.app-sandbox = true` and `com.apple.security.files.user-selected.read-write = true`. The calendar entitlement is added later by `schedule`, not here. After `make release`, `codesign -dv build/Build/Products/Release/Chrono.app` shows `flags=0x10002(adhoc,runtime)`.
7. `git status` after a build and test run shows no generated or build artefacts.
8. Target dependency rule check: `ChronoFeatures` has no `import GRDB`, `import EventKit` or `import Carbon` (enforced by a `make lint` grep step).

## Out of Scope (Deferred)

- **CI pipeline (GitHub Actions):** this is a personal project with no remote yet. Add it once a remote exists.
- **Notarization, Developer ID distribution, Sparkle updates:** personal use only, run locally.
- **App icon artwork:** a placeholder icon for now. Real artwork can come with `design-system` or later.
- **All feature behaviour:** it belongs to the other 12 modules.

## Resolved Decisions

1. **XcodeGen:** approved as a dev-time tool, installed with `brew install xcodegen`, version 2.49.0 at time of writing.
2. **Bundle identifier:** `local.chrono.Chrono`.
3. **Code signing:** no Apple Developer account. Builds are **ad-hoc signed** (`CODE_SIGN_IDENTITY = "-"`, `DEVELOPMENT_TEAM` empty, `CODE_SIGN_STYLE = Manual`). This is the minimum macOS needs to run an arm64 binary and to apply the sandbox entitlements. Known consequence: Calendar and Notifications permissions (TCC) may be requested again after a rebuild changes the binary's signature. This is acceptable for personal use.
4. **Hardened runtime: Release builds only** (decided 2026-12-05). Xcode omits `--options runtime` for ad-hoc signing, so Release passes it through `OTHER_CODE_SIGN_FLAGS`. Debug can't use it: under the hardened runtime, library validation rejects Xcode's ad-hoc-signed `Chrono.debug.dylib` ("different Team IDs") and the app crashes at launch. The sandbox stays on in every configuration. The `ChronoUITests` target sets `ENABLE_HARDENED_RUNTIME = NO`: otherwise Xcode signs the UI-test runner with the runtime and it fails to load the ad-hoc test bundle for the same reason. This affects test artefacts only. Release also sets `CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO`, because Xcode otherwise adds `get-task-allow` to ad-hoc Release builds and leaves them open to a debugger.
