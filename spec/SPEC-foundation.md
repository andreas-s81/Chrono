# Spec: foundation — V1

Status: implemented (2026-12-05). Revised 2026-12-05: Non-Functional Requirements added; menu bar moves to `MenuBarExtra`; one network exception for public holidays (resolved decision 8).
Module id: `foundation` (see `spec/capability-map.md`). Depends on: —

## Objective

Set up a Chrono project that builds, tests and lints from one command each, so that every later module only adds code and never reworks the structure. This spec also defines the **project-wide conventions** (tech stack, layout, code style, testing, boundaries). Every other `SPEC-<module>.md` inherits them and only records where it differs.

User: the developer (you, plus agents working on the repo). Done looks like this: a fresh clone runs `make bootstrap && make test` green and launches an empty, sandboxed Chrono window.

## Tech Stack

| Concern | Choice |
|---|---|
| OS target | macOS 27.0 (deployment target = latest; no back-deployment) |
| Toolchain | Xcode 27.2, Swift 6.4, **Swift 6 language mode, strict concurrency = complete** |
| UI | SwiftUI scenes first: `Window` (main window), `MenuBarExtra` with `.menuBarExtraStyle(.window)` (menu bar companion), `Commands` (menus). AppKit only where SwiftUI has no API (global hotkey, app activation, Dock reopen), wrapped in a `ChronoSystem` adapter or kept in `App/` |
| State | Observation (`@Observable`), `@MainActor` view models, dependencies injected through initializers and `Environment` |
| Persistence | GRDB.swift 7.x (SwiftPM; exact version pinned in `Package.resolved`) on SQLite with WAL |
| Project generation | XcodeGen (`project.yml` is the source of truth; `Chrono.xcodeproj` is generated and git-ignored) |
| Formatting / lint | `swift format` 6.4, which ships with the toolchain; config in `.swift-format` |
| Unit tests | Swift Testing (`import Testing`) |
| UI smoke tests | XCTest / XCUITest (app target only) |
| Logging | `os.Logger`, subsystem = bundle id, one category per module id |
| System integrations | `URLSession` to the public-holiday API (one host, `schedule` D16), UserNotifications (break reminders and idle prompts), Carbon `RegisterEventHotKey` (global ⌥Space), `CGEventSource` idle time (idle threshold) |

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
│   ├── AppDelegate.swift          → NSApplicationDelegate (Dock reopen, termination checkpoint)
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
│   │   ├── ChronoSystem/          → macOS adapters behind ChronoCore protocols: holiday API client, notifications,
│   │   │                            global hotkey, idle time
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
App  →  ChronoFeatures, ChronoData, ChronoSystem, ChronoDesign   (wires concrete implementations into protocols,
                                                       and design data such as the tag palette into view models)
```

`ChronoFeatures` never imports GRDB, EventKit or Carbon. It talks to protocols defined in `ChronoCore`, which keeps every view model testable with in-memory fakes.

**Where each module lives:**

| Module id | Code lives in |
|---|---|
| design-system | ChronoDesign |
| persistence | ChronoCore (protocols, models) + ChronoData |
| app-shell | ChronoFeatures/Shell + App |
| timer-core | ChronoCore/Timer (+ ChronoData active-session store) |
| schedule | ChronoCore/Schedule + ChronoSystem (holiday API client, notifications, idle time) + ChronoFeatures/Schedule |
| tags | ChronoFeatures/Tags (+ repository in ChronoData) |
| tracker | ChronoFeatures/Tracker |
| menu-bar | ChronoFeatures/MenuBar + ChronoSystem (hotkey) + App (`MenuBarExtra` scene wiring) |
| timeline | ChronoCore/Timeline (layout, overlap math) + ChronoFeatures/Timeline |
| analytics | ChronoCore/Analytics + ChronoFeatures/Analytics |
| data-portability | ChronoCore/Export + ChronoData/Backup + ChronoFeatures/Portability |
| command-palette | ChronoCore/Search + ChronoFeatures/CommandPalette |

## Code Style

```swift
import ChronoCore
import Observation

/// Time is always injected. No call site reads `Date.now` directly.
public protocol TimeSource: Sendable {
    var now: Date { get }
}

/// Presentation state for the Today screen. Imports no SwiftUI: the view reads state and calls intents.
@MainActor
@Observable
public final class TodayViewModel {
    public private(set) var entries: [TimeEntry] = []
    public private(set) var loggedToday: Duration = .zero
    public private(set) var failure: TodayFailure?

    private let entryStore: any EntryStore      // port (protocol) from ChronoCore
    private let time: any TimeSource
    private let calendar: Calendar

    public init(entryStore: any EntryStore, time: any TimeSource, calendar: Calendar) {
        self.entryStore = entryStore
        self.time = time
        self.calendar = calendar
    }

    /// Called from the view's `.task`, so it is cancelled when the view disappears.
    public func reload() async {
        guard let today = calendar.dateInterval(of: .day, for: time.now) else {
            failure = .calendarHasNoDay
            return
        }
        do {
            entries = try await entryStore.entries(overlapping: today)
            loggedToday = DayTotals.activeDuration(of: entries)   // domain rule lives in ChronoCore
        } catch {
            failure = .loadFailed(error)
        }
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
- **Clean code, constants and architecture.** See [Non-Functional Requirements](#non-functional-requirements): they are binding for every module.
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
  - Meet the Non-Functional Requirements below; a module isn't done until its code does.
- **Ask first:**
  - Adding any SwiftPM dependency or Homebrew tool.
  - Changing entitlements or sandbox settings.
  - Changing module boundaries, target dependency rules or the capability map.
  - Altering a migration that has already run on your real data.
  - Changing the on-disk data location or the export format version.
- **Never:**
  - Make network calls or add telemetry or analytics SDKs. The one exception is `schedule`'s public-holiday fetch (resolved decision 8).
  - Commit `Chrono.xcodeproj`, `build/`, `.build/` or real user data.
  - Disable the sandbox (any configuration), or the hardened runtime in Release.
  - Delete or overwrite the user's database without first taking a snapshot.
  - Skip, disable or weaken a test to get to green.
  - Put feature logic in `App/`.
  - Read `Date.now` directly outside `SystemTimeSource`.

## Non-Functional Requirements

Added 2026-12-05. Every module inherits these, just like the conventions above. A module spec may tighten a rule; it can loosen one only through a Resolved Decision that names the rule and the reason.

Each rule says how it is checked:
- **lint**: already enforced by `make check-fast` (rule ids from `CONSTRAINTS.md`);
- **planned**: a check to add to `scripts/check-boundaries.sh` and `CONSTRAINTS.md` in its own commit (see Follow-up below); until then it is a review rule;
- **review**: checked when a module's work is reviewed, against this list;
- **measured**: a number recorded in `CONSTRAINTS.md` "Measured, not yet enforced".

### Clean code (CC)

| Id | Rule | Check |
|---|---|---|
| CC1 | **One responsibility per type, one primary type per file**, the file named after it. Small helpers that only serve that type may share its file as `private`. | review |
| CC2 | **Size limits:** a function or computed property ≤ 40 lines; a SwiftUI `body` ≤ 50 lines (extract subviews or `@ViewBuilder` properties); a type ≤ 250 lines; a file ≤ 400 lines; ≤ 5 parameters (otherwise a parameter struct); nesting ≤ 3 levels (use `guard` and early returns). | planned (file and function length) / review |
| CC3 | **Names follow the Swift API Design Guidelines.** No abbreviations except well-known ones (`id`, `url`, `db` inside GRDB closures). Booleans read as assertions (`isRunning`, `hasOverlap`). Names say what, not how (`activeDuration`, not `secondsCalc`). | review |
| CC4 | **No dead code:** no commented-out code, unused declarations or parameters, and no `TODO`/`FIXME` (floor). | lint (floor) / review |
| CC5 | **No crash operators in production code:** no `!` force unwrap, `try!`, `as!` or implicitly unwrapped optionals. Use `guard`, typed errors or a safe default. `preconditionFailure` only for a provably unreachable branch, with a comment saying why. Tests use `#require`. | planned |
| CC6 | **Public API is documented:** every `public` declaration has a `///` summary. Comments explain *why*; the code says *what*. | review |
| CC7 | **Immutable and value-typed by default:** `let` over `var`; models are `struct`/`enum`; reference types only where identity matters (`@Observable` view models, actors for shared state) and then `final`. | review |
| CC8 | **Narrowest access control:** `private` by default, `internal` inside a target, `public` only for API another target uses. GRDB records stay `internal` (persistence). | review |
| CC9 | **One home per rule, no speculative abstraction:** logic used twice moves to one place; a new protocol needs a second conformer or a test fake that needs it. | review |

### No magic numbers or strings (MN)

A *magic value* is a literal whose meaning is not obvious where it is used, or the same literal written in more than one place. Chrono has none in production code.

| Id | Rule | Check |
|---|---|---|
| MN1 | **Visual numbers come from `ChronoDesign`:** spacing (`Spacing`), radius (`Radius`), type (`ChronoFont`), opacity (`Opacity`), durations and curves (`Motion`), colours (tokens, B4). A size that belongs to one view (sidebar width 200/224/280, ring diameter) is a named constant in a `private enum Layout` at the top of that view's file; a size two features share becomes a token. | lint for colours (B4); planned for numeric literals in `.padding`, `.frame`, `.opacity`, `.cornerRadius`, `.font(.system(size:))`, `.animation` under `ChronoFeatures` |
| MN2 | **Domain numbers are named next to their rule** in `ChronoCore`: limits (`TagName.maxLength = 40`, `EntryTitle.maxLength = 500`), defaults (`ScheduleDefaults.weeklyTarget`), thresholds (`IdleDefaults.threshold`), retention counts. When a limit is repeated in an SQL `CHECK`, a test asserts the two agree. | review / test |
| MN3 | **Time arithmetic uses types, not numbers:** `Duration` with named helpers (`.minutes(45)`, `.hours(8)`) and the injected `Calendar` for days, weeks and months. Never `* 60`, `/ 3600`, `86_400` or "a day is 24 h". | planned (`3600`, `86400`, `86_400` in `Sources/`) |
| MN4 | **Identifiers are typed constants, declared once:** setting keys (`SettingKey`), `UserDefaults` keys, accessibility identifiers (`enum AccessibilityID` per feature), SF Symbol names (`enum Symbol`), notification and hotkey identifiers, the log subsystem and categories (`LogCategory`), file names and extensions, launch arguments (`AppConfiguration`), and table and column names (GRDB `Columns`). | planned (string literals in `accessibilityIdentifier(`, `Image(systemName:`, `Logger(subsystem:`, `UserDefaults` calls) |
| MN5 | **User-facing text lives in String Catalogs:** one `Localizable.xcstrings` per target that shows text (`ChronoFeatures`, `ChronoDesign`, `App`), with `defaultLocalization: "en"` in `Package.swift`. Views use `LocalizedStringKey` / `LocalizedStringResource` with `bundle: .module`. V1 ships English only, but no sentence is built by concatenating strings. | review / planned (catalog has no stale or missing keys) |
| MN6 | **Formatting goes through format styles:** `Duration.TimeFormatStyle`, `Date.FormatStyle`, `.percent`, or one named formatter in `ChronoCore` (`DurationFormat.clock` → `01:42:21`, `DurationFormat.compact` → `5h 24m`). No `String(format: "%02d")` and no hand-built date strings at a call site. 12/24-hour time and the first weekday come from the locale and `Calendar`. | planned (`String(format:` in `Sources/`) |
| MN7 | **Allowed literals:** `0`, `1` and `-1`; `2` for halving or doubling when the meaning is plain; empty strings and collections; the token tables inside `ChronoDesign`; `#Preview` and `PreviewFixtures` data; and expected values in tests (a test spells its numbers out). | — |

### Architecture (AR): clean architecture with modern SwiftUI

The targets map onto clean architecture: `ChronoCore` holds the entities, use cases and **ports** (store and system protocols); `ChronoData` and `ChronoSystem` are **adapters**; `ChronoFeatures` and `ChronoDesign` are **presentation**; `App/` is the **composition root**. Dependencies point inward only (target dependency rule, B1–B2).

| Id | Rule | Check |
|---|---|---|
| AR1 | **Views are layout.** A view reads state, shows it and sends intents (`model.pause()`). No I/O, business rules, date maths or validation in a view. | review |
| AR2 | **View models are `@MainActor @Observable final class`**, one per screen, popover, sheet or inspector. They import `Observation` and `ChronoCore`, not SwiftUI or AppKit, so they test without rendering. State is `private(set)`; intents are methods; async work is `async` and is started from the view's `.task` or `.task(id:)`. | enforced by B14 and B22 (no `import SwiftUI`, `AppKit` or `ChronoDesign` in a view-model file) |
| AR3 | **Domain logic is pure `ChronoCore`:** timer maths, schedule and target rules, overlap detection, analytics aggregation, export encoding and search ranking are `Sendable` value types or functions with no UI, database or clock of their own. | lint (B2) / review |
| AR4 | **Observation only:** `@Observable`, `@State` to own, `@Bindable` to bind, `@Environment` with `@Entry` keys for app-wide dependencies (stores, theme, time source, calendar). No `ObservableObject`, `@Published`, `@StateObject`, `@EnvironmentObject` or Combine. One source of truth: a derived value is computed, never stored twice. | planned |
| AR5 | **Structured Swift concurrency:** UI on the main actor; shared mutable state in an `actor`; `.task`, `async let` and task groups. An unstructured `Task {}` only bridges a synchronous UI event to async code, and its owner keeps and cancels it. No `DispatchQueue` (B5), completion handlers in new APIs, `Thread.sleep` or `@unchecked Sendable` without a reason (B6). | lint (B5, B6) / review |
| AR6 | **Native scenes and navigation:** `Window` for the main window, `MenuBarExtra(.window)` for the menu bar, `Commands` for menus; `NavigationSplitView` with a value-typed selection (`ShellRoute`); sheets and inspectors driven by optional state (`.sheet(item:)`, `.inspector(isPresented:)`); `@FocusState` for focus; `.keyboardShortcut` for shortcuts; `.fileExporter`/`.fileImporter` with `Transferable` for files; `Charts` for charts. | review |
| AR7 | **Time-driven UI uses `TimelineView`** (`.periodic(from:by:)`, `.everyMinute`), never `Timer.publish` or sleep loops. Nothing redraws on a schedule when no timer runs or nothing time-based is visible. | planned (`Timer.publish`, `Timer.scheduledTimer`) |
| AR8 | **Reuse through SwiftUI's own tools:** shared styling is a `ViewModifier`, `ButtonStyle` or component in `ChronoDesign`, not a copied modifier chain. `AnyView` only at the shell slot boundary (app-shell); everywhere else `some View` and `@ViewBuilder`. | planned (`AnyView` outside `Shell/` and `App/`) |
| AR9 | **Errors are typed and surfaced:** each domain has an error enum; view models turn errors into a user-facing message state; nothing fails silently (B7, floor). | lint (B7) / review |
| AR10 | **Every view has a `#Preview`** built from the in-memory fakes and `PreviewFixtures` (`@Previewable @State` for bindings), in both themes for screens. | review |
| AR11 | **No singletons or global mutable state** (B8); no `static var`. The composition root builds the graph once. | lint (B8) / planned (`static var`) |
| AR12 | **Dependencies:** Apple frameworks and GRDB only (Ask first for more). | review |

### Quality attributes (QA)

| Id | Attribute | Requirement | Check |
|---|---|---|---|
| QA1 | Responsiveness | Cold launch to an interactive main window ≤ 1.0 s with 10,000 entries; switching screens ≤ 100 ms; no database call on the main actor (GRDB async APIs only). | measured (`os_signpost` intervals `launch`, `route`) |
| QA2 | Energy | 0 wakeups per second when no timer runs and the window and menu bar popover are hidden; at most one UI update per second while a timer runs (AR7). | measured (Activity Monitor energy, `powermetrics`) |
| QA3 | Memory | ≤ 150 MB resident with 10,000 entries after every screen has been visited. | measured |
| QA4 | Reliability | No data loss on crash or force quit: the active session is saved on every state change (timer-core); every destructive action (restore, delete-all) takes a snapshot first; migrations are append-only. | test |
| QA5 | Privacy and security | User data stays on the Mac; the only network access is the keyless public-holiday fetch (B8 and its exception), sandbox in every configuration, hardened runtime in Release. Logs mark user content (titles, notes, tag names) `privacy: .private`. Files only through user selection. | lint / review |
| QA6 | Accessibility | Every control has a label; the core loop (start, pause, tag, commit, navigate) works with the keyboard alone; WCAG AA contrast (design-system tests); Reduce Motion honoured; VoiceOver announces a running timer at most once a minute. From `tracker` on, UI smoke flows run `performAccessibilityAudit()` (the revisit trigger in `CONSTRAINTS.md` "Not adopted"). | test / review |
| QA7 | Localisation readiness | MN5 and MN6: no hard-coded user-facing strings, formats or week starts. | review |
| QA8 | Maintainability | Specs match the code (update the spec first); `ChronoCore`/`ChronoData` coverage ≥ 95% (CONSTRAINTS); view-model files ≥ 90% line coverage. | lint (coverage gates, `make coverage`) / measured |
| QA9 | Observability | One `Logger` category per module id (`LogCategory`); errors at `.error`, lifecycle at `.notice`; an error's description is logged `privacy: .private`, since it can carry a tag name, a title or a path, while Chrono's own names, counts, ids and status codes are `.public` (revision 3, 2026-12-06); signposts around launch, route changes and DB queries that have a budget. | review |

### Definition of done (every module)

A module is done when, in addition to its own Success Criteria:
1. no new CC5, MN or AR finding is added (planned checks once they exist; review until then);
2. every new user-facing string is in a String Catalog and every new identifier is a typed constant;
3. every new view has a preview and every new view model has tests;
4. its QA numbers that apply are measured once and written into `CONSTRAINTS.md`.

### Follow-up

- Add the **planned** checks to `scripts/check-boundaries.sh` as new rules (B9 onward) and to `CONSTRAINTS.md`, warning first like B2–B8. This is a separate commit; it needs no new tool, since all of them are `grep`/line-count checks.
- Existing code was scanned on 2026-12-05: no force unwraps and no Combine. Inline accessibility identifiers (8), `Logger(subsystem:` literals (4), layout literals in `SidebarView` and `StartupErrorView` (2) and the shell's user-facing strings move to typed constants and a String Catalog as part of the app-shell revision.

## Success Criteria

1. From a clean clone, `make bootstrap && make build` succeeds with **zero warnings**. The package and app target build in Swift 6 mode with complete strict concurrency, and warnings are treated as errors.
2. `make test-unit` runs at least one passing test in each of `ChronoCoreTests`, `ChronoDataTests` and `ChronoFeaturesTests`. The `ChronoDataTests` test opens an in-memory GRDB `DatabaseQueue`, which proves GRDB resolves and links.
3. `make test-ui` launches the app and asserts that the main window exists with title "Chrono".
4. `make lint` exits 0.
5. `make run` opens a window titled "Chrono" that shows a placeholder `NavigationSplitView` with no sidebar items yet.
6. `codesign -d --entitlements - build/Build/Products/Debug/Chrono.app` shows `com.apple.security.app-sandbox = true` and `com.apple.security.files.user-selected.read-write = true`. The network-client entitlement is added later by `schedule` (resolved decision 8), not here. After `make release`, `codesign -dv build/Build/Products/Release/Chrono.app` shows `flags=0x10002(adhoc,runtime)`.
7. `git status` after a build and test run shows no generated or build artefacts.
8. Target dependency rule check: `ChronoFeatures` has no `import GRDB`, `import EventKit` or `import Carbon` (enforced by a `make lint` grep step).

## Out of Scope (Deferred)

- **CI pipeline (GitHub Actions):** this is a personal project with no remote yet. Add it once a remote exists.
- **Notarization, Developer ID distribution, Sparkle updates:** personal use only, run locally.
- **App icon artwork:** moved to `design-system` (revised 2026-12-05), now that the designs include it (`chrono_app_icon/`).
- **All feature behaviour:** it belongs to the other 12 modules.

## Resolved Decisions

1. **XcodeGen:** approved as a dev-time tool, installed with `brew install xcodegen`, version 2.49.0 at time of writing.
2. **Bundle identifier:** `local.chrono.Chrono`.
3. **Code signing:** no Apple Developer account. Builds are **ad-hoc signed** (`CODE_SIGN_IDENTITY = "-"`, `DEVELOPMENT_TEAM` empty, `CODE_SIGN_STYLE = Manual`). This is the minimum macOS needs to run an arm64 binary and to apply the sandbox entitlements. Known consequence: Calendar and Notifications permissions (TCC) may be requested again after a rebuild changes the binary's signature. This is acceptable for personal use.
4. **Hardened runtime: Release builds only** (decided 2026-12-05). Xcode omits `--options runtime` for ad-hoc signing, so Release passes it through `OTHER_CODE_SIGN_FLAGS`. Debug can't use it: under the hardened runtime, library validation rejects Xcode's ad-hoc-signed `Chrono.debug.dylib` ("different Team IDs") and the app crashes at launch. The sandbox stays on in every configuration. The `ChronoUITests` target sets `ENABLE_HARDENED_RUNTIME = NO`: otherwise Xcode signs the UI-test runner with the runtime and it fails to load the ad-hoc test bundle for the same reason. This affects test artefacts only. Release also sets `CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO`, because Xcode otherwise adds `get-task-allow` to ad-hoc Release builds and leaves them open to a debugger.
5. **Menu bar companion is a SwiftUI `MenuBarExtra` with the `.window` style** (2026-12-05), not `NSStatusItem` + `NSPopover`. The `menu-bar` spec must show early that the global ⌥Space hotkey can open and close it; if it can't, that spec records the fallback to an `NSStatusItem` adapter in `ChronoSystem`. *2026-12-06: the fallback was taken, with a non-activating panel rather than a popover (`SPEC-menu-bar.md` D1, D17; written without your review).*
6. **Non-Functional Requirements added** (2026-12-05): clean code, no magic numbers or strings, clean architecture with modern SwiftUI, and quality attributes. They apply to new work at once. Existing code is brought in line during the app-shell revision.
7. **The "Golden Gate" design variants are not adopted where they conflict** (2026-12-05): Chrono stays on macOS 27 and GRDB (built and tested), not "macOS 16+" and SwiftData. From those variants Chrono takes `MenuBarExtra`, the `@Entry` environment macro (already in use) and `Transferable` exports.
8. **One network exception: public holidays** (2026-12-05, `SPEC-schedule.md` D15–D17). `schedule` fetches public holidays from the Nager.Date API (`https://nagerholidays.com/api`, HTTPS, two read-only endpoints) through one client in `ChronoSystem`, sending only a year and a country code, and caches them in the database so the app works offline. This adds the `com.apple.security.network.client` entitlement and a `CONSTRAINTS.md` B8 exception for that one file. No other network access, sync, accounts or telemetry; any further host is Ask first. The Mac's calendars (EventKit) are not used.
9. **`App/` may import `ChronoDesign`** (2026-12-06, revision 3). It passes design data to view models, so they keep to AR2 and import only `Observation` and `ChronoCore`: the tags screen and editor get `TagPalette.presets` as plain hex strings. `ChronoFeatures`' views keep importing `ChronoDesign` for tokens and components. The rule is that a view model holds identifiers and domain values and a view turns them into design values: the theme is ChronoCore's `AppearanceTheme`, which the shell's views map to a `ChronoTheme` (`SPEC-app-shell.md`). `ChronoDesign` stays a leaf that depends on no other module. Rule B22 keeps `ChronoDesign` out of `*ViewModel.swift` files.
