# Constraints

Last reviewed: 2026-12-06 by Andreas Sefrin (cut down to the checks that pay for themselves)

The checks that run automatically. A rule is here only if it protects something that is hard to see in review
(architecture, privacy, testability, honest tests) and rarely fires on legitimate code. Everything else in
`spec/SPEC-foundation.md`'s Non-Functional Requirements is a review guideline, not a gate.

**Changing a rule:** if a rule is wrong for a change, don't work around it quietly. Change the rule here and in its
script, and say so in the commit message. No exception tables or expiry dates.

## Floor

`make floor` (`scripts/floor_guard.py`) reads only the lines added since the merge base with `main`, so on `main` it
checks uncommitted work. Exit 0 is clean, 1 is a finding, 2 means the guard could not run.

- **No silenced checker:** `swift-format-ignore`, `swiftlint:disable`, `nonisolated(unsafe)`, `@preconcurrency`, suppressed warnings, `unsafeFlags`.
- **No stub or swallowed error:** `fatalError()` or `fatalError("not implemented")`, an empty `catch {}`, `#if false`.
- **No skipped test:** `XCTSkip`, `withKnownIssue`, `-skip-testing`, and in test files `.disabled(`, `.enabled(if: false)` or a condition forced with `|| true`. Spec Never: "Skip, disable or weaken a test to get to green". The one test turned off on purpose: the `*PerformanceTests` suites carry `.measuredOnAMac` and don't run on CI (foundation resolved decision 10).
- **No weaker compiler:** removing warnings as errors, Swift 6 mode, strict concurrency or the Release hardened runtime from `Package.swift` or `project.yml`.
- **Entitlements:** any change is reported (spec Ask first).
- **No secrets:** private keys, cloud and VCS tokens, quoted `api_key`/`password`/`token` values.

Deleting a test whose behaviour a spec removed is fine: delete it, and name the spec decision in the commit.

## Boundaries

`make lint` (`scripts/check-boundaries.sh`), production code in `App/` and `Sources/` only. Every rule blocks. The ids
are stable; gaps are rules that were dropped.

| Rule | What | Why |
|------|------|-----|
| B1 | `ChronoFeatures` imports no GRDB, EventKit or Carbon | Screens talk to `ChronoCore` protocols, so they test with fakes |
| B2 | `ChronoCore` imports no SwiftUI, AppKit, GRDB, EventKit or Carbon | The domain is pure and tests without a UI or a database |
| B3 | No `Date.now`, `Date()`, `= .now` or `timeIntervalSinceNow` outside `TimeSource.swift` | Time is injected; tests use no real clock |
| B21 | No `Calendar.current` in `Sources/` outside `#Preview` | The calendar is injected, so tests fix the time zone and week rules |
| B4 | No hex literals, `Color(red:/hex:)`, `Color(.sRGB, …)` or `NSColor(red:)` in `ChronoFeatures` or `App/` | Themes switch in one place (design-system criterion 8) |
| B6 | `@unchecked Sendable` has a `//` comment on its line or within 2 lines above | It switches off a compiler check, so it says why it is safe |
| B8 | No `static let/var shared` or `instance`, no `import Network`, and `URLSession` only in `ChronoSystem/NagerHolidayClient.swift` | Local-only app: the public-holiday fetch is the one network call (`SPEC-schedule.md` D16) |
| B11 | No `3600` or `86400` literals | A day is not always 86,400 s; use `Duration` and the injected `Calendar` |
| B22 | No `import SwiftUI`, `AppKit` or `ChronoDesign` in `*ViewModel.swift` or `*ViewModel+*.swift` | View models test without rendering (NFR AR2, foundation resolved decision 9) |

## Gates

| Check | Command | Runs at |
|-------|---------|---------|
| Format: zero `swift format lint --strict` findings | `make lint` | check-fast |
| Compiler: zero errors or warnings, Swift 6, strict concurrency | `make test-unit` | check-task |
| Unit tests pass | `make test-unit` | check-task |
| Performance budgets (`*PerformanceTests`) hold, measured on a Mac; CI turns them off | `make test-perf` (also inside `make test-unit` on a Mac) | check-task, pre-push hook |
| `ChronoCore` and `ChronoData` line coverage ≥ 80% (other targets and view-model files are printed only) | `make coverage` | check-task |
| UI smoke flows pass, with `auditAccessibility()` on built screens | `make test-ui` | check-task |
| Release build compiles with the hardened runtime | `make release` | check-full |

| Stage | Command | Contains |
|-------|---------|----------|
| After each edit | `make check-fast` | floor guard, lint, boundaries |
| When a task is done | `make check-task` | check-fast, unit tests (with the performance budgets), coverage, UI smoke tests |
| Before every push | pre-push hook (`make install-push-hook`) | `make test-perf` |
| Pull request | `make check-full` | check-task without the performance budgets, Release build (run by CI) |

The gate is the pull request: `.github/workflows/ci.yml` runs the `check-full` steps on every PR, and nothing else runs on `main`. Locally `make check-fast` after each edit is enough for a commit; `make check-task` when a task is done.
