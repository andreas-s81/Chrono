# Constraints

Last reviewed: 2026-12-06 by Andreas Sefrin

This file is Chrono's quality bar. It is the source of truth: the `make` targets and scripts mirror it, and
when they disagree this file wins. The rules come from `spec/SPEC-foundation.md`; this file adds numbers,
commands and where each check runs.

**Do not weaken this file to make a change pass.** Fix the code, or add a row to Exceptions with an owner
and an expiry date, in a commit of its own. Tightening is silent. Loosening is reported by `make floor`.

## Floor (always enforced, always blocks)

Checked by `make floor` (`scripts/floor_guard.py`). It reads only the diff against the merge base with
`main`, including untracked files, so on `main` it checks uncommitted work. Exit 0 means clean, 1 means a
violation and 2 means the guard could not run. A finding names the rule and the location, never the text.

- No new suppressions: `swift-format-ignore`, `swiftlint:disable`, `nonisolated(unsafe)`, `@preconcurrency`, suppressed warnings or `unsafeFlags`. Reason: each one switches off a check this file relies on.
- No unfinished work: `TODO`, `FIXME`, `fatalError()` or `fatalError("not implemented")`, an empty `catch {}`, code compiled out with `#if false`. Reason: the spec forbids silent failure, and a stub passes a type check.
- No test made easier: `.disabled(` or `.enabled(if: false)` in a test file (in app code `.disabled(` is the SwiftUI modifier), `XCTSkip`, `withKnownIssue`, `-skip-testing`, `#if false` or a condition forced with `|| true` in a test file, fewer `X.allCases` in a test file (a parameterized test narrowed, such as a contract test run on one store), a deleted test file, fewer `@Test` in a test file, or fewer `#expect`/`#require`/`XCTAssert` in a test that is still there (matched by name; a test rewritten under a new name starts fresh). Reason: spec Boundaries, "Never skip, disable or weaken a test to get to green".
- Retired tests: a test, or some of its assertions, may be removed when an approved spec decision removed the behaviour it tested, and only if it is listed under [Retired tests](#retired-tests) with that decision (added 2026-12-05). Reason: a test of behaviour that no longer exists proves nothing, and rewriting it just to keep the counts up hides what changed. The guard prints each new row as a notice and reports a row that cites no `SPEC-<module>.md` decision id; an unlisted removal is still a finding.
- No weakened compiler or formatter settings: warnings as errors, Swift 6 mode, `SWIFT_STRICT_CONCURRENCY: complete`, the hardened runtime in Release, `swift format --strict`, a `.swift-format` rule switched off or a longer `lineLength`. Reason: the compiler is the bar's external check.
- No lowered coverage numbers in `scripts/coverage.sh` and no later warn-until date in the `Makefile`. Reason: those are this file's thresholds, enforced in code.
- No weakened guard: any line removed from `scripts/check-boundaries.sh`, `scripts/coverage.sh` or `scripts/floor_guard.py`, any change to the `Makefile`'s `test-unit` recipe, and `|| true` added to the `Makefile` are reported (added 2026-12-06). Additions to the scripts pass. Reason: those scripts and that recipe are where the bar is enforced, and the guard can't tell a rewritten check from a dropped one, so a human looks. A change to them goes in a commit of its own, like an exception.
- No entitlements change without a human: any diff to `*.entitlements` is reported. Reason: spec "Ask first" on entitlements and sandbox settings.
- No secrets in source: private keys, cloud and VCS tokens, quoted `api_key`/`password`/`token` values. Reason: the repo has no secrets by design (no accounts; the one network call, the public-holiday fetch, needs no key).
- No weakened rule in this file: a removed rule, a loosened number or a new exception is reported. A number moves the wrong way only against its direction: its own ("≥ 80%", "at most 40") or else its row's ("must not fall", "must not grow"); a number with neither is reported on any change. In "Measured, not yet enforced" the reason column is history and isn't compared, and Today is checked against the bound in its Direction column, or with no bound against its previous value in that direction. Raising a number never needs an exception.

## Enforced with numbers

"Blocks" means the command exits non-zero. Rules added with this file **warn until 2026-12-19 and block
from 2026-12-20** (`CONSTRAINTS_WARN_UNTIL` in the `Makefile`), so existing work can settle first. Run a
script directly instead of through `make` and every rule blocks.

| Dimension | Rule | Reason | Checked by | Blocks | Runs at |
|-----------|------|--------|-----------|--------|---------|
| Types | Zero compiler errors or warnings, Swift 6 mode, strict concurrency | The compiler is the one external opinion here. Warnings as errors keeps it binding | `make test-unit` (SwiftPM build) | always | check-task |
| Format | Zero `swift format lint --strict` findings | One formatter decides, so diffs show logic and not whitespace | `make lint` | always | check-fast |
| B1 Features imports | `ChronoFeatures` imports no GRDB, EventKit or Carbon | View models talk to `ChronoCore` protocols, so screens stay testable with fakes | `make lint` (`scripts/check-boundaries.sh`) | always | check-fast |
| B2 Core purity | `ChronoCore` imports no SwiftUI, AppKit, GRDB, EventKit or Carbon | The domain is pure, so it tests without a UI or a database | `make lint` | after 2026-12-19 | check-fast |
| B3 Clock | No `Date.now`, `Date()`, `= .now` or `timeIntervalSinceNow` in `App/` or `Sources/` outside `TimeSource.swift` | Spec: time is injected, and unit tests use no real clock | `make lint` | after 2026-12-19 | check-fast |
| B4 Colours | No hex literals, `Color(red:/hex:)`, `Color(.sRGB, …)` or `NSColor(red:)` in `ChronoFeatures` or `App/` | Spec: feature views use `ChronoDesign` tokens only, so themes switch in one place (design-system criterion 8) | `make lint` | always | check-fast |
| B5 Concurrency | No `DispatchQueue` or `DispatchSemaphore` in `App/` or `Sources/`, outside the quit snapshot's semaphore (see Exceptions) | Spec: structured concurrency only. Today there are zero queues and that one semaphore, so the count stays there | `make lint` | after 2026-12-19 | check-fast |
| B6 Unchecked Sendable | `@unchecked Sendable` has a `//` comment on its line or within 2 lines above | Spec: it needs a comment explaining why it is safe | `make lint` | after 2026-12-19 | check-fast |
| B7 `try?` | `try?` has a `//` comment on its line or within 2 lines above; a `//` inside a string literal is not a comment | Spec: allowed only for best-effort reads, with a comment. A silent `try?` on a write loses data | `make lint` | after 2026-12-19 | check-fast |
| B8 Local-only | No `static let/var shared` or `instance`, `URLSession` or `import Network`, outside the holiday client (see Exceptions) | Spec Never: no singletons, no network calls or telemetry | `make lint` | after 2026-12-19 | check-fast |
| B9 Crash operators | No postfix `!` force unwrap, `try!` or `as!` in `App/` or `Sources/` (strings and comments ignored) | Spec NFR CC5: a crash is not error handling; use `guard`, a typed error or a default | `make lint` | after 2026-12-19 | check-fast |
| B10 Layout numbers | No number other than 0 or 1 in `.padding`, `.frame`, `.opacity`, `.cornerRadius`, `.animation` or `.font(.system(size:))` in `ChronoFeatures` or `App/`, outside `#Preview` blocks (NFR MN7 allows sample values there) | Spec NFR MN1: sizes come from `ChronoDesign` tokens or a named `Layout` constant, so the design changes in one place | `make lint` | after 2026-12-19 | check-fast |
| B11 Time units | No `3600` or `86400` literals (with or without `_`) | Spec NFR MN3: time maths uses `Duration` and the injected `Calendar`; a day is not always 86,400 s | `make lint` | after 2026-12-19 | check-fast |
| B12 Identifiers | No string literal passed to `accessibilityIdentifier(`, `Image(systemName:`, `systemImage:`, `Logger(subsystem:`, `forKey:` or `UserDefaults(suiteName:`, outside `#Preview` blocks and `ChronoDesign/Gallery/` (NFR MN7 sample data) | Spec NFR MN4: identifiers are typed constants declared once, so tests and code can't drift apart | `make lint` | after 2026-12-19 | check-fast |
| B13 Formatting | No `String(format:` | Spec NFR MN6: format styles respect the locale; printf strings don't | `make lint` | after 2026-12-19 | check-fast |
| B14 View models | No `import SwiftUI` or `AppKit` in a `*ViewModel.swift` file | Spec NFR AR2: view models test without rendering | `make lint` | after 2026-12-19 | check-fast |
| B15 Observation | No `ObservableObject`, `@Published`, `@StateObject`, `@EnvironmentObject` or `import Combine` | Spec NFR AR4: one state model, Observation | `make lint` | after 2026-12-19 | check-fast |
| B16 Ticking | No `Timer.publish` or `Timer.scheduledTimer` | Spec NFR AR7: clocks tick through `TimelineView`, which stops when nothing is visible (energy, QA2) | `make lint` | after 2026-12-19 | check-fast |
| B17 Type erasure | `AnyView` only in `ChronoFeatures/Shell/` and `App/` | Spec NFR AR8: the shell's slots are the one type-erased boundary | `make lint` | after 2026-12-19 | check-fast |
| B18 Global state | No stored `static var` (computed ones pass) | Spec NFR AR11: no global mutable state | `make lint` | after 2026-12-19 | check-fast |
| B19 File size | A Swift file in `App/` or `Sources/` is at most 400 lines | Spec NFR CC2: one responsibility per file | `make lint` | after 2026-12-19 | check-fast |
| B20 Function size | A function, initializer, subscript, `deinit` or computed property is at most 40 lines, a `body` at most 50 (declaration to closing brace) | Spec NFR CC2: small units read and test one thing | `make lint` | after 2026-12-19 | check-fast |
| B21 Calendar | No `Calendar.current` in `Sources/` outside `#Preview` blocks (`App/` picks the calendar and injects it) | Spec: the calendar is injected like the clock, so tests fix the time zone and week rules | `make lint` | after 2026-12-19 | check-fast |
| B22 View-model imports | No `import SwiftUI`, `AppKit` or `ChronoDesign` in a view-model file, `*ViewModel+*.swift` extensions included (added 2026-12-06) | Spec NFR AR2 and foundation resolved decision 9: a view model holds identifiers and domain values, and its views turn them into design values. `App/` passes design data such as the tag palette in | `make lint` | after 2026-12-19 | check-fast |
| Unit tests | All Swift Testing suites pass | Spec: `make lint test` green before every commit | `make test-unit` | always | check-task |
| Coverage gate | `ChronoCore` and `ChronoData` line coverage ≥ 80% | Spec gate since the persistence module | `make coverage` (`COVERAGE_MIN`) | always | check-task |
| Coverage view models | Each `*ViewModel.swift` file in `Sources/` ≥ 90% line coverage | Spec NFR QA8: view models hold the screen logic and test without rendering, so that is where unit tests must reach. A view's line coverage says little, so the feature target as a whole is only measured | `make coverage` (`VIEWMODEL_MIN`) | after 2026-12-19 | check-task |
| Coverage target | `ChronoCore` and `ChronoData` line coverage ≥ 95% | A round target chosen on 2026-12-05. Today 97.5% and 99.2%, so it allows a bit of slack and still catches a real drop | `make coverage` (`RATCHET_MIN`) | after 2026-12-19 | check-task |
| UI smoke | All XCUITest flows pass | Spec: ≤ 10 flows proving launch, navigation and the core loop | `make test-ui` | always | check-task |
| Accessibility audit | UI flows over a built screen call `auditAccessibility()` (`AppUITests/AccessibilityAudit.swift`, which lists its exemptions) | Spec NFR QA6. Adopted with the first real screen (`tags`) | `make test-ui` | always | check-task |
| Release build | Release configuration compiles with the hardened runtime | Spec Never: no disabling the hardened runtime in Release; Debug doesn't exercise it | `make release` | always | check-full |

## Where each check runs

| Stage | Command | Contains | Budget |
|-------|---------|----------|--------|
| After each edit | `make check-fast` | floor guard, `swift format lint --strict`, boundaries B1-B8 | seconds (0.7s on 2026-12-05); boundaries B9-B20 run here too since 2026-12-05 |
| When a task is done | `make check-task` | check-fast, unit tests, coverage, UI smoke tests | no limit (decided 2026-12-05; about 20s warm today) |
| Before commit or merge | `make check-full` | check-task, Release build | no limit |

There is no CI and no git remote, so `make check-full` before committing is the last gate. The UI tests
launch the app through the XCUITest runner, and macOS may ask for Accessibility access for
`ChronoUITests-Runner`.

## Measured, not yet enforced

| Metric | Today (2026-12-06, after the review fixes) | Direction | Why not enforced |
|--------|-------------------|-----------|------------------|
| `ChronoCore` line coverage | 97.4% (4052/4159) | must not fall below 95% | enforced through the target above; listed here so the actual value is on record |
| `ChronoData` line coverage | 97.6% (1533/1571) | must not fall below 95% | same |
| `ChronoFeatures` line coverage | 88.5% (12750/14412) | — (view-model files are gated instead: "Coverage view models") | A view's line coverage says little about whether it is right (decided 2026-12-05). Fell from 99.2% with app-shell: `ShellCommands` (menu commands) runs only inside the app and is covered by UI flows 2–4, not unit tests. Most of the view lines counted here come from the `*RenderingTests`, which only check that a view draws at its size: crash smoke tests, not behaviour checks (noted 2026-12-06) |
| `ChronoDesign` line coverage | 95.7% (2041/2132) | must not fall | Spec sets no number; the views are covered by drawing the gallery in both themes |
| `ChronoSystem` line coverage | 65.8% (335/509) | — | the lines that call macOS only run inside the app: the notification system (`SystemNotificationClient`), and since menu-bar the status item, panel and global shortcut adapters |
| Unit test count | 926 tests in 167 suites | must not fall | counted across all 5 test targets; the floor guard catches removals per file |
| Timer command on GRDB, session with 1,000 pauses | 16 ms (slowest of 7 commands, on disk) | must stay under 50 ms | asserted by `TimerPerformanceTests` (spec timer-core criterion 14); listed so the margin is on record |
| 1-year fetch, 10,000 entries with 3 pauses each | 78 ms | must stay under 150 ms | asserted by `TimerPerformanceTests` (criterion 14, second point); same |
| `totals(startingIn: nil)`, 10,000 entries and 50 tags | 9 ms | must stay under 50 ms | asserted by `PerformanceTests` (tags criterion 10) |
| Data the tags screen reads first, same database | 10 ms | must stay under 100 ms | asserted by `PerformanceTests`; stands in for "cards within 100 ms of ⌘4", drawing not instrumented |
| A year of daily targets, 50 overrides and two years of holidays | 2 ms | must stay under 20 ms | asserted by `SchedulePerformanceTests` (schedule criterion 12) |
| The tracker's day (63 rows) in about 10,000 entries | 5 ms | must stay under 100 ms | asserted by `PerformanceTests` (tracker criterion 11) |
| A week (98 blocks) and a month (434 blocks) of the timeline in 10,000 entries | 7 ms and 11 ms | must stay under 100 ms and 150 ms | asserted by `PerformanceTests` (timeline criterion 10) |
| What the analytics screen loads for 90 days and for the year to date (fetch, aggregates, one report), 10,000 entries over two years | 45 ms and 52 ms | must stay under 150 ms and 250 ms | asserted by `PerformanceTests` (analytics criterion 8); the 366 day streak lookback means every range loads about a year of entries |
| A snapshot of 10,000 entries (5 MB, on disk) and their JSON export | 19 ms and 93 ms | must stay under 1 s each | asserted by `PortabilityPerformanceTests` (data-portability criterion 8) |
| What the command palette reads from GRDB when it opens (10,000 entries, 50 tags) | 68 ms | must stay under 150 ms | asserted by `PerformanceTests` (command-palette criterion 5) |
| Indexing those entries (main actor) and the slowest keystroke (a query that matches nothing) | 51 ms and 14 ms | must stay under 150 ms and 50 ms | asserted by `PalettePerformanceTests` |
| check-fast wall time | 3.6s (boundaries 1.6s, swift format 1.5s, floor guard 0.5s) | must stay under 5s | anything slower leaves the edit loop |
| UI smoke flows | 10 (launch and menu-bar panel, navigation, theme, window close and reopen, tags, schedule, tracker, timeline, portability, palette); analytics extends navigation | grows to ≤ 10 | spec caps the flow count; the floor guard catches removals |
| check-full wall time | 66s warm | — | recorded for comparison; no budget (decided 2026-12-05) |

`make coverage` prints all of these. Update this table when a number moves and stays moved. Today is a record, not a bar: `make floor` reports it only when it leaves its Direction column's bound or, with no bound, moves against that direction.

## Not adopted (decided 2026-12-05)

| Dimension | Why not | Revisit when |
|-----------|---------|-------------|
| Secret and dependency scanning (gitleaks, osv-scanner) | They need new Homebrew tools (spec: ask first) and the app has no credentials; its only network access is a keyless, read-only public-holiday fetch. The floor's secret patterns are a narrow stand-in. **The only external checks are the Swift compiler and swift-format.** | a network feature, a second SwiftPM dependency, or a git remote/CI |
| Accessibility audit (`XCUIApplication.performAccessibilityAudit()`) | Adopted 2026-12-05 with `tags`: see "Accessibility audit" under "Enforced with numbers" | — |
| Web performance and accessibility (Lighthouse, axe) | Native macOS app, no URL to test | never, unless a web surface appears |

## Retired tests

Tests or assertions removed together with the behaviour they tested (see the Floor). One row per test; `*` as the
test name retires a whole file. Rows stay as history; the floor guard skips the listed tests.

| ID | Test (`path › name`) | Change | Behaviour removed | Spec decision | Date |
|----|----------------------|--------|-------------------|---------------|------|
| R1 | `Packages/ChronoKit/Tests/ChronoCoreTests/ModelValidationTests.swift › defaults` | assertion removed (`tag.isDefaultBillable`) | tags default to billable | SPEC-timer-core.md D8 | 2026-12-05 |
| R2 | `Packages/ChronoKit/Tests/ChronoCoreTests/ModelValidationTests.swift › negativeAccumulatedIsInvalid` | removed | a session's accumulated total (sessions store their pauses instead) | SPEC-timer-core.md D10 | 2026-12-05 |

## Exceptions

A row needs an owner, a reason and an expiry no more than 90 days out. Adding one is reported by
`make floor`, so it gets seen.

| ID | Rule | Path | Reason | Owner | Expires |
|----|------|------|--------|-------|---------|
| E1 | B8 | `Packages/ChronoKit/Sources/ChronoSystem/NagerHolidayClient.swift` | The one network call: public holidays from `nagerholidays.com` (`SPEC-schedule.md` D16, foundation resolved decision 8) | Andreas Sefrin | 2027-03-04 |
| E2 | B5 | `App/AppDelegate.swift` (`applicationShouldTerminate`) | The "On Quit" snapshot waits up to 5 s on a `DispatchSemaphore`: `.terminateLater` needs the main actor, which AppKit doesn't run while it waits to terminate (checked in the running app: the reply never came). Revisit if AppKit gains an async terminate hook | Andreas Sefrin | 2027-03-06 |
