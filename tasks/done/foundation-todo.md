# Tasks: foundation

Source: `tasks/plan.md`, `spec/SPEC-foundation.md`

---

## Task 1: ChronoKit package with targets, GRDB and first tests

**Description:** Create the local SwiftPM package `Packages/ChronoKit`. It has five library targets (`ChronoCore`, `ChronoData`, `ChronoSystem`, `ChronoDesign`, `ChronoFeatures`) wired to the target dependency rule, and three test targets. It uses Swift 6 language mode with warnings as errors, and depends on GRDB 7.x for `ChronoData` only. It contains `TimeSource` and `SystemTimeSource` in `ChronoCore`, an empty placeholder per remaining target, and one real test per test target. Also add the root `.gitignore`, and a `Makefile` with `test-unit` and `clean` only.

**Acceptance criteria:**
- [x] `swift test --package-path Packages/ChronoKit` passes:
  - `ChronoCoreTests` checks that `SystemTimeSource` returns a time within 1 s of the system clock;
  - `ChronoDataTests` opens an in-memory `DatabaseQueue` and runs `SELECT 1`;
  - `ChronoFeaturesTests` builds a placeholder `RootViewModel` and checks its title is "Chrono".
- [x] The package builds with zero warnings. Swift 6 mode and warnings-as-errors are confirmed by temporarily adding an unused variable: the build must fail, then the variable is removed.
- [x] Only `ChronoData` depends on GRDB. `ChronoFeatures` depends only on `ChronoCore` and `ChronoDesign`.

**Verification:**
- [x] Tests pass: `make test-unit`
- [x] Manual check: `swift package --package-path Packages/ChronoKit show-dependencies` lists only GRDB

**Dependencies:** None

**Files likely touched:**
- `.gitignore`, `Makefile`
- `Packages/ChronoKit/Package.swift` (+ `Package.resolved`)
- `Packages/ChronoKit/Sources/ChronoCore/Time/TimeSource.swift`
- `Packages/ChronoKit/Sources/{ChronoData,ChronoSystem,ChronoDesign}/<Target>.swift` (one-line placeholders)
- `Packages/ChronoKit/Sources/ChronoFeatures/Shell/RootViewModel.swift`
- `Packages/ChronoKit/Tests/{ChronoCoreTests,ChronoDataTests,ChronoFeaturesTests}/*.swift`

**Estimated scope:** M. There are about 10 files, but most are placeholders of 1–5 lines.

---

## Task 2: XcodeGen project and thin sandboxed app target

**Description:** Install XcodeGen and write `project.yml` for the `Chrono` macOS app target, with:
- bundle id `local.chrono.Chrono`, deployment target 27.0;
- Swift 6, strict concurrency complete, warnings as errors;
- hardened runtime and ad-hoc signing;
- entitlements `app-sandbox` and `files.user-selected.read-write`;
- a dependency on the `ChronoFeatures` product.

The app has `ChronoApp` (`@main`, a `WindowGroup` titled "Chrono" that shows a placeholder `RootView` from `ChronoFeatures/Shell` with an empty `NavigationSplitView`), `AppDelegate`, and `AppConfiguration` (parses `-ChronoInMemoryStore`). Add `bootstrap`, `generate`, `build` and `run` to the `Makefile`.

**Acceptance criteria:**
- [x] `make bootstrap && make build` succeeds with zero warnings.
- [x] `make run` opens a window titled "Chrono" with an empty sidebar and a placeholder detail view.
- [x] `codesign -d --entitlements - build/Build/Products/Debug/Chrono.app` shows `app-sandbox` and `files.user-selected.read-write` set to true, After `make release`, `codesign -dv build/Build/Products/Release/Chrono.app` shows `flags=0x10002(adhoc,runtime)` and the Release app launches. The hardened runtime applies to Release only (spec resolved decision 4).

**Verification:**
- [x] Build succeeds: `make build`
- [x] Tests still pass: `make test-unit`
- [x] Manual check: launch the app and look at the window; run the `codesign` commands above

**Dependencies:** Task 1

**Files likely touched:**
- `project.yml`, `Makefile`
- `App/ChronoApp.swift`, `App/AppDelegate.swift`, `App/AppConfiguration.swift`
- `App/Info.plist`, `App/Chrono.entitlements`, `App/Resources/Assets.xcassets`
- `Packages/ChronoKit/Sources/ChronoFeatures/Shell/RootView.swift`

**Estimated scope:** M

---

## Task 3: UI smoke test target

**Description:** Add the `ChronoUITests` UI-testing target to `project.yml` and to the `Chrono` scheme's test action. Add one smoke test that launches the app with `-ChronoInMemoryStore YES` and asserts that a window titled "Chrono" exists. Add `test-ui` and `test` (= `test-unit` + `test-ui`) to the `Makefile`. This is the highest-risk task in the module, so stop and ask rather than weaken it if macOS blocks it.

**Acceptance criteria:**
- [x] `make test-ui` passes. Any one-time macOS permission prompt is noted in the hand-off for you to grant.
- [x] The test launches with `-ChronoInMemoryStore YES`, and `AppConfiguration` exposes `usesInMemoryStore == true` (also covered by a unit test of the parser).
- [x] `make test` runs the unit and UI suites and is green.

**Verification:**
- [x] Tests pass: `make test`
- [x] Manual check: the Xcode test report shows the `ChronoUITests` test executed (not skipped)

**Dependencies:** Task 2

**Files likely touched:**
- `project.yml`, `Makefile`
- `AppUITests/LaunchSmokeTests.swift`
- `App/AppConfiguration.swift` (if the parser needs changes) and its unit test

**Estimated scope:** S

---

## Checkpoint A: after Tasks 1–3 ✅ (2026-12-05)
- [x] `make test` green: 6 unit tests and 1 UI smoke test
- [x] `make run` launches a sandboxed "Chrono" window
- [x] `git status` shows no generated or build artefacts

---

## Task 4: Lint, format, boundary check and coverage

**Description:** Add a `.swift-format` config (4-space indent, 120 columns). Add `make lint` (strict `swift format lint` over `App`, `Packages` and `AppUITests`, plus a grep that fails if any file under `Sources/ChronoFeatures` imports `GRDB`, `EventKit` or `Carbon`). Add `make format` and `make coverage`: coverage prints line coverage for `ChronoCore` and `ChronoData` from the `swift test --enable-code-coverage` profile via `xcrun llvm-cov report`. Format the existing code so lint passes.

**Acceptance criteria:**
- [x] `make lint` exits 0 on the codebase.
- [x] Adding `import GRDB` to a file in `ChronoFeatures` makes `make lint` fail with a message naming the file. The test import is then removed.
- [x] `make coverage` prints a per-target line-coverage percentage for `ChronoCore` and `ChronoData`. The 80 % gate is not enforced yet because the targets are nearly empty; enforcement starts with `persistence`.

**Verification:**
- [x] `make lint && make test && make coverage`
- [x] Manual check: the boundary-violation test above

**Dependencies:** Task 3

**Files likely touched:**
- `.swift-format`, `Makefile`
- `scripts/check-boundaries.sh`, `scripts/coverage.sh`
- any existing Swift files reformatted

**Estimated scope:** S

---

## Checkpoint B: module complete
- [x] All 8 success criteria in `spec/SPEC-foundation.md` checked off in the working tree (2026-12-05), after `make clean`, deleting `Chrono.xcodeproj` and running `make bootstrap`:
  1. `make build`: no compiler warnings. The only "warning" line is the `appintentsmetadataprocessor` log message Xcode prints on every app build.
  2. `make test-unit`: 6 tests across `ChronoCoreTests`, `ChronoDataTests` (in-memory GRDB `SELECT 1`) and `ChronoFeaturesTests`.
  3. `make test-ui`: `testLaunchShowsMainWindowTitledChrono` passes.
  4. `make lint`: exit 0.
  5. `make run`: the "Chrono" window with an empty sidebar and the placeholder appears (UI test plus a manual launch).
  6. Debug: `app-sandbox` and `user-selected.read-write` are true. Release: exactly those two entitlements, `flags=0x10002(adhoc,runtime)`, and it launches.
  7. `git status`: `Chrono.xcodeproj`, `build/` and `.build/` are ignored.
  8. Boundary check: a planted `import GRDB` in `ChronoFeatures` fails `make lint` with the file named; lint passes once it's removed.
- [x] `git status` shows only intended source files: no `Chrono.xcodeproj`, `build/` or `.build/`
- [x] Human review. Committed with your OK: `58af78d` docs, `495b023` scaffold.
- [x] After the commit: `git clone` into the scratchpad and run `make bootstrap && make lint && make test` there: green, and the clone's `git status` stays clean
- [x] Move `tasks/plan.md` and `tasks/todo.md` to `tasks/done/foundation-*.md`
