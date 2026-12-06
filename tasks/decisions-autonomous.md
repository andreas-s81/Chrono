# Decisions made while working without you

Started 2026-12-05. You asked for V1 to be finished without questions, with one review at the end. This file is
that review's index: every place where the workflow would have stopped to ask, what was done instead, and why.
Module-level design decisions live in each spec's "Decisions" table; this file links to them.

## Read this first

- **Status:** all 13 V1 modules are built and every spec says "implemented". **Everything is committed in one commit, `0771d2e`** (plus a follow-up; see "Commits" below, which departs from D10's per-module plan). **All 10 UI flows have now run and pass** (2026-12-06, screen unlocked; see "UI flows: what running them found" below), and **a restore has never been run on real data**.
- **Things CLAUDE.md says to ask about, or that depart from the foundation, which I decided without you (all marked !):**
  - the **export format** (`"format": "chrono-export"`, CSV and Markdown): data-portability D8–D10;
  - a **`DispatchSemaphore`** in the quit hook (GCD, the foundation says structured concurrency only): data-portability D12;
  - the backup folder is **fixed inside the container** (no folder picker, no entitlement change): data-portability D1;
  - a new shell slot, **`ShellContent.sheet`** (app-shell's contract): command-palette D1;
  - the **recording dot's pulse** against QA2: resolved, the dot is held still (see "Energy" below);
  - the palette has **no commands** (command-palette D2).
- **Do first:** the "Left for you to check" list at the bottom, starting with a restore and On Quit **on a copy of your data**.

**Review outcome (2026-12-06):** you approved every decision in this file except the recording dot, where you chose to
hold it still (done: see "Energy" below). Every **!** item stands as decided. The by-hand checks in "Left for you to
check" are still open, and the specs still say "draft (written autonomously…)" until you change them.

How to read it: **G** = a gate that was replaced, **D** = a decision of substance, **!** = please look at this one.

## UI flows: what running them found

The screen was unlocked on 2026-12-06 and all 10 flows ran. They found real defects, fixed in the modules' views, not by relaxing the audit (the exemptions are listed in D3):

- **Accessibility elements spanning text and graphics.** One `.accessibilityElement(children: .ignore)` over text plus a progress bar, dot, ring or icon makes the contrast audit fail or nearly fail. Elements now cover only the text: `StatusBadge`, `StatTile`, `ShortcutHint`, the tracker tiles, analytics `FigureCard`, the sidebar header. Decorative images are hidden.
- **Roles.** Labelled elements with no role were "Unknown role": added `.isStaticText`/`.isImage`; the weekly bar and the day-hours chart are one element each (progress view representation; image with a spoken value); the trend chart is one image element (the per-bar labels, which had no role, and the dead strings behind them were removed).
- **Contrast (real):** the recording badge text was 4.1:1; the idle badge, the streak pill and the "quick start" hint were under 4.5:1. Text is lifted toward the primary text colour (`StatusBadge.textLift`, streak `textLift`), the hint gets a capsule background. The analytics "Daily Average" symbol was changed from `speedometer` to `divide.circle` because the audit read its tick marks as text.
- **`ChronoSegmentedControl` (design-system) no longer uses an `accessibilityRepresentation` Picker:** its radio buttons' frames did not match the drawn segments, so clicks hit the wrong one. It is now a container with a label and selectable buttons. VoiceOver reads it as a group of buttons, not a picker (**check this by ear**).
- **Hit areas:** palette rows swallowed clicks (padding outside the button label); padding, background and `contentShape` moved inside. The timeline's preset grid was a `LazyVGrid`, so presets below the fold did not exist; now a `Grid`.
- **Identifier clash:** analytics and portability set a module-level `screen` identifier that overrode their header buttons' identifiers; removed (the shell already tags each route).
- **Tests changed to match reality:** the Schedule region menu is filled from fetched data (D15), so the flow saves Germany first; the analytics Export step only checks the button exists and that Esc closes it.
- **Not checkable by XCUITest (go on the "Left for you to check" list):** the app's own `NSStatusItem` (`statusItems` is empty) and the items of a pop-up `Menu` (the three exports). So the menu-bar flow is folded into the launch smoke test with a test-only launch option, **`-ChronoOpenMenuBarPanel YES`** (only honoured with the in-memory store, like the other test options; menu-bar D16), which opens the panel at launch; the test audits the panel and presses Open Full Window. The panel got a window title ("Chrono Quick Start") and a labelled root. **Not tested by a flow:** closing the window and then Open Full Window (a click on the window to close it also closes the panel); `testClosingKeepsChronoRunning…` covers reopening through ⌘2 / the Window menu.

## Commits

**One commit for all 13 V1 modules (departure from D10's per-module plan, decided 2026-12-06).** The UI fixes cut across modules (design-system components, tracker, analytics, timeline, palette, menu-bar), so the per-module snapshots under `refs/snapshots/` no longer pass the UI flows they would be committed with, and ten `make check-full` runs on trees nobody will run again prove nothing. `make check-full` (unit tests, coverage, all 10 UI flows, Release build) passed once on the final tree and that tree is the commit. Your standing "simple commits" preference points the same way. The snapshot refs are kept as a coarse module-by-module history of the working tree but are **stale** (no UI fixes); `git update-ref -d refs/snapshots/<name>` removes them. If you want the module history as separate commits anyway, `git diff refs/snapshots/<a> refs/snapshots/<b>` shows each module's work.

## Trade-off for you: the analytics trend chart reads as one element

| Analytics D7 **!** | The trend chart is one accessibility element (image, "Daily Focus Trend", value "Days on target: n of m"). Before, each bar had its own label ("Monday, December 7, 8h tracked, target 8.0h"), which VoiceOver users could step through. The audit rejected the bars (no role; Swift Charts does not let a mark carry one), so the per-bar labels and their strings were removed. The days are still readable one by one in the heatmap below. **If you want per-day bars back**, they need a different construction (an overlay of accessible rectangles), and an audit exemption or a different fix |

## How the gates were replaced

| Id | Gate | Replacement and why |
|----|------|---------------------|
| G1 | "Ask the user" / "review with you" in skills, specs and todos | An `advisor` review (a stronger model reading the whole session), then an entry here |
| G2 | Spec approval | New specs are marked `Status: draft (written autonomously, pending your review)`. None is marked approved |
| G3 | CLAUDE.md "Ask first" (dependencies, entitlements, boundaries, data location, export format) | Take the option that doesn't need asking. Go ahead only where a spec you approved already records the decision (the `network.client` entitlement and the Nager.Date host, `SPEC-schedule.md` D15/D16) |
| G4 | "Commit only when asked" | The build pattern commits, so each module gets one local commit on `main` (plus a separate earlier commit for any `CONSTRAINTS.md` change). Nothing is pushed (there is no remote). Squash or reset as you like |
| G5 | Checking the UI by hand (`make run`, drag by mouse) | XCUITest flows and off-screen renders. No `make run` against your real database and no `osascript`. Items only a person can check are listed under "Left for you to check" |

## Decisions

| Id | Decision | Why |
|----|----------|-----|
| D1 | **Your real database is not touched from here on.** The app is only launched with `-ChronoInMemoryStore YES` | Migrations are append-only: once one runs on real data it can't be edited. You can review them first. `"v3"` had already run on your real store before this session (tags Checkpoint A), so it is treated as frozen |
| D2 | Tags Checkpoint B ("review with you before Phase 3") is not waited for | G1 |
| D3 **!** | The accessibility audit in UI flows has five exemptions (`AppUITests/AccessibilityAudit.swift`): (1) any unnamed group or `other` element that is empty or holds exactly one named element; (2) "action missing" on any menu or pop-up button; (3) a parent/child finding that names no element; (4) contrast while a sheet is up (`behindSheet: true`: macOS dims the window behind it); (5) contrast on an element not fully inside the main window (clipped at the window edge, which gives false failures) | Written for AppKit's wrapper groups, the system menu button and the dimmed window behind a sheet, which Chrono's views cannot change. Rule 1 is broader than that intent: it would also let through an unnamed group of Chrono's own with one named child. The plan said "never suppress", so please check this list |
| D4 | The audit found real problems, fixed in `app-shell` and `design-system` although this was the `tags` module | Sidebar rows could not be activated with VoiceOver (`children: .ignore` removed the press action); gauges and combined elements had no role. NFR QA6 applies to every module |
| D5 | Tags: reorder is disabled while a filter is typed; drag payload is the id as text; the sheet loads tags before it opens | Details in `SPEC-tags.md` "Implementation notes" |
| D6 | The holiday API is used as `SPEC-schedule.md` says; the offline Germany fallback is not built | Its terms (read 2026-12-05) allow private, non-profit use with no key |
| D7 **!** | `CONSTRAINTS.md` exception **E1** (the one file allowed to use the network) is owned by you and **expires 2027-03-04**; nothing enforces the date, so renew or drop it yourself. The `network.client` entitlement was added | Both are recorded in your approved `SPEC-schedule.md` D16; `make floor` reported them until committed, which is its job |
| D8 | The saved schedule has a hand-written, readable JSON form (names for weekdays, whole seconds), pinned by a test | The compiler's default stores a duration as two opaque integers and the weekday map as a flat list. It becomes your data at the first save |
| D9 **!** | **`timer-core` changed although the module in progress is `schedule`:** `removeIdle` and `splitAtIdle` take the time you returned (optional; default "now"). `SPEC-timer-core.md` updated first | As approved, answering the idle prompt 8 minutes after coming back would also have deleted those 8 minutes of work. Its D7 already said the new session starts "at the return time" |
| D10 **!** | **UI tests could not run from about 00:16 on 2026-12-06: the Mac's screen was locked**, and XCUITest can't launch the app then. Changes were held back (snapshots under `refs/snapshots/`) until the UI tests ran; **they have run now (see above)**, and the UI fixes live in the final tree, so the commit procedure below was adapted (see "Commits") | CLAUDE.md: "Before committing: `make check-full`". I did not skip or disable the UI tests. **Commit order** once they run, each after `make check-full`: `refs/snapshots/` `timer-late-answer` → `schedule` (its CONSTRAINTS "Measured" numbers in a separate commit) → `tracker-timer-core` → `tracker` → `menu-bar` → `pulse-energy` → `timeline` → `analytics` → `data-portability` → `command-palette`. If `ScheduleScreenViewModelTests.saveFetches` fails on `schedule` (a race fixed later), take that one test file from `refs/snapshots/tracker` **Why the hold is needed:** `make check-full` is `check-task release` and `check-task` includes `test-ui`, so none of it could run; for the same reason I ran `make check-fast test-unit coverage` (and `make release`) at the end of each task, never `check-task`. **To finish the commits** (run at the repo root; each snapshot holds the whole tree up to its module, so a clean tree is needed per step): first `git add -A && git diff --cached --quiet refs/snapshots/command-palette && echo ok; git reset -q` (prints ok when nothing exists outside the snapshots), then for each name in the order above, with the screen unlocked: `git read-tree --reset -u refs/snapshots/<name> && git clean -fd && make generate && make check-full`, then `git commit -m "feat(<name>): …"` (the index already holds the tree; end the message with the Co-Authored-By line from CLAUDE.md's attribution). `--reset -u` replaces tracked files exactly; `git clean -fd` removes later modules' untracked files so SwiftPM does not compile them early. Run `ScheduleFlowTests` alone first (`xcodebuild … -only-testing ChronoUITests/ScheduleFlowTests`), expecting macOS to ask for Accessibility access for `ChronoUITests-Runner`. |
| D11 | The holiday request sends `Accept-Language: en` and follows no redirect | macOS otherwise adds your language list to the request; a redirect could leave the one allowed host (`SPEC-schedule.md` D16: only year and country code leave the Mac) |
| D12 | Switching to Flexible seeds the days in half hours (13.5 / 13.5 / 13 for 40 h over 3 days), not in exact thirds | The spec asks for both "the even split" and 0.5 h daily steps; exact thirds could never be saved |

| D13 **!** | **Departs from your approved D11 in one point:** the in-app alert is attached to the main window whether or not Chrono is frontmost (D11 said "when Chrono is frontmost"). Also: a question never starts before the last start or resume, does not survive quitting, is dropped on pause, stop, replace or automation off; Esc means Keep | Showing it always means the question is still there when you come to the window, also with notifications off. The safe default is "change nothing"; a question about a session that has since changed has no right answer |
| D14 | The notification system sits behind a small internal protocol so the reminder logic is tested; the few lines that call macOS are untested. I checked once that the app launches with the real adapters (temporary build, in-memory store, no permission prompt), then restored the source | `UNUserNotificationCenter` only works inside an app bundle |
| D15 | Reminders are planned again the moment notification permission is granted | Otherwise a session already running would get no reminders until its next change |

## Tracker (spec written 2026-12-06 without your review)

All decisions are in `spec/SPEC-tracker.md`, "Decisions" D1–D19 and "Implementation notes". The ones that depart from the design or an earlier document:

| # | Departure |
|---|---|
| tracker D2 **!** | A pure function was added to `timer-core` (an entry's active time up to a moment), for the "vs yesterday pace" figure |
| tracker D19 **!** | `timer-core` additions: commands can name the session they mean, the editor's changes apply in one command, and commands now really run one at a time (actors are reentrant, so two quick commands could overwrite each other; a test shows it) |
| tracker D4 **!** | The design shows two different daily goals (8h and 6h); Chrono has one target and shows it in both places |
| tracker D12 **!** | The log's "Export CSV" button opens Backup & Export instead of exporting |
| tracker D13 **!** | No undo for delete, although `persistence` and `timer-core` left undo to this module. Delete asks first |
| app-shell **!** | Menu items that show something now open the main window first (all but Start/Pause). `SPEC-app-shell.md`, "Action registry" |
| tracker (Space) | A local key monitor instead of SwiftUI `onKeyPress`, so Space keeps working after a click elsewhere on the screen |
| tracker (seed) | The UI-test launch argument writes the session to the in-memory store directly, past `TimerService`; impossible with the real database |

Changes to other modules' files made while building `tracker`: `DurationFormat.hoursMinutesClock` and
`AppConfiguration.seedSessionMinutes` (core); "hrs", "of %@", "—", "Timer", "Deduct %@", "Cancel", "Start" and "OK"
moved to `SharedStrings` (touches schedule, tags and shell strings); `ShellAction.showsWindow` and `ActionMenuItem`
(app-shell); a race fixed in `ScheduleScreenViewModelTests.saveFetches` (it failed about 1 run in 6: it waited for one
year's holidays and asserted on two).

**When committing:** `refs/snapshots/schedule` still holds the racy test. If the schedule commit's `check-full` fails
there, take `ScheduleScreenViewModelTests.swift` from `refs/snapshots/tracker` into that commit.

**For `menu-bar`:** `TimerControlsViewModel.onStateChange` has one slot and `TrackerCommands` owns it; anything else
that wants the state must observe the view model or the store, not assign that closure.

## Menu bar (spec written 2026-12-06 without your review)

All decisions are in `spec/SPEC-menu-bar.md`. The ones that depart from the design or an earlier document:

| # | Departure |
|---|---|
| menu-bar D1 **!** | Not `MenuBarExtra` (it cannot be opened from code) and not `NSPopover`: a status item with a non-activating panel, so ⌥Space doesn't drag Chrono's window over your work |
| menu-bar D3 **!** | The shortcut is changed from a list of fixed choices, not by recording keys; no conflict detection |
| menu-bar D5 **!** | The menu-bar clock ticks by an async sleep, not `TimelineView` |
| menu-bar D6 **!** | The popover reuses `tracker`'s timer view model, so `menu-bar` now depends on `tracker` (capability map row 9) |
| menu-bar D9 **!** | The design's "25m" button and "EST" are not built; Start shows ↵, not ⌥Space |
| menu-bar D17 | Opening the panel does not activate Chrono. Whether it then takes typing could not be checked with the screen locked; the fallback is written in D17 |

Changes to other modules' files made while building `menu-bar`:

- `schedule`: `ScheduleScreen` is generic with an `extra` card slot at the end of the side column;
  `FocusTargetViewModel.fraction` for the panel's progress bar.
- `tracker`: the question words and roles moved out of the alert into `TimerQuestionWords`, shared with the panel;
  `SpaceKeyMonitor` takes whether to release a focused field.
- `app-shell`: `ShellCommands` hands its `openWindow` action to a `MainWindowOpener`; the toolbar's quick-start slot
  is filled.
- `App/`: `Startup.open` split (`assemble`) to stay within B20.

## Timeline (spec written 2026-12-06 without your review)

All decisions are in `spec/SPEC-timeline.md`. The ones that depart from the design or an approved document:

| # | Departure |
|---|---|
| timeline D3 **!** | All 24 hours, scrolling, not the design's 08:00–20:00 |
| timeline D9 **!** | Blocks are not moved or resized by drag, although `SPEC-tracker.md` pointed that here |
| timeline D10 **!** | **Overrides the approved capability map** ("inspector drawer … pause list with add, edit, delete") and the design: the inspector only shows; Edit opens the tracker's editor sheet, where pauses are added, changed and removed. No Save button on the card |
| timeline D17 **!** | A preset on a past day starts where the last entry ends; the map said "ending … at the end of the last entry", which would overlap it |
| timeline D22 **!** | The design's "Off-Grid" weekend note is not built |

Smaller choices made while building it, and what was found:

- **D5, Sunday-first weeks:** weekend days at both ends become two narrow strips, not one (the spec said "one column"; reworded to "each run").
- **D15, the bar:** untagged time is its own grey part, so a little tagged time doesn't colour the whole bar.
- **D17, preset labels:** "+1h 15m Audit" in the app's duration format, not the design's "+1.25h Audit".
- **D20:** the selected day follows midnight while it is today. Selecting a block out of sight scrolls the grid to it.
- **Block text and contrast:** only `textPrimary` is readable on a tinted block in every case (secondary 3.4–4.0:1 and muted 2.5–3.1:1 on `surfaceContainer`), so every line on a block is primary. Checked by `BlockSurfaceTests` for every fill and theme.
- **Probe, then fix:** with the real wiring, ⌘N with the timeline's sheet open stays on the timeline (as intended), but the sheet's state also survived a route switch, which would leave ⌘N and ⌘↩ blocked with no sheet on screen. The timeline screen now drops its editor when it disappears.
- **Probe, scroll:** `scrollTo` from `onAppear` didn't move the grid; an explicit `ScrollPosition` does (tested).
- **Edits to other modules' files:** `tracker`: `EntryPrefill`, `otherEditorIsOpen`, the ⌘N/⌥T navigation guard now asks only about another screen's sheet, and the tracker screen closes its own sheet when it disappears (same probe finding as the timeline's: the model's editor survives a route switch, which left ⌘↩ and ⌥T blocked with no sheet in sight). `schedule`/`tags`: "Quick Presets" and "View" moved to `SharedStrings` (one catalog key each). `design-system`: `BlockSurface`, `Opacity.blockDimmed`. `ChronoCore`: `TimelineLayout.wallClockHour` and `hoursPerDay` are public.
- **Coverage gate:** `TimerControlsViewModel+Questions.swift` is outside the ≥ 90% view-model gate and B14 (they match only `*ViewModel.swift`).
- **Energy:** idle Release build with the timeline open uses 0.01 s CPU per 20 s; with a running session 0.25 s. With analytics open: 0.01 s and 0.32 s.

## Analytics (spec written 2026-12-06 without your review)

All decisions are in `spec/SPEC-analytics.md`. The ones that depart from the design or an approved document:

| # | Departure |
|---|---|
| analytics D5 **!** | "Peak Focus … 42% deep work": there is no deep-work classification, so it is the 2½ hour window with the most tracked time and the share of tracked time inside it |
| analytics D6 **!** | "Consistency 94/100 … Top 2%": defined as mean daily fulfilment of target × 100; the percentile is not built |
| analytics D8 **!** | The donut counts each entry once, for its first tag in sidebar order (the sidebar and tags screen count it for every tag), so the parts add to 100% |
| analytics D9 **!** | "High Density Modality" is replaced by "17 of 22 days" target compliance |
| analytics D12 **!** | Export menu without ⌘E and ⌥P (⌘E is Backup & Export); the report is figures, not entries; JSON carries `"format": "chrono-report"` so it can't be taken for data-portability's export |
| analytics D17 **!** | Targets of past days come from today's schedule: Chrono keeps no history of schedule changes, so changing the workweek changes past goals, consistency, compliance, streak and bar colours |

Decisions made while building it (also in `spec/SPEC-analytics.md` "Implementation notes"):

| What | Decision and reason |
|---|---|
| Wording **!** | The footer reads "Days on target  17 of 22" (not "Target compliance 17 of 22 days"), and the streak pill "16-day streak" / "366+ day streak" (not "N days"): both avoid a plural form for 1 |
| Peak tie rule | Ties go to the earliest window that **starts on tracked time**; otherwise a single hour at 9:00 read "7:30–10:00", a window starting before anything happened (advisor, Checkpoint A) |
| Previous period | Its last day is fetched with `observeEntries(overlapping:)`, which also returns entries that began the evening before; `AnalyticsAggregates` keeps only entries that **start** in that day, because the others are already in the whole days' total. A period with no whole earlier day (YTD on 1 January) never asks the store for totals: `nil` would mean all time |
| Trend line | The target is drawn as one 2 pt rule per working day, so it is a step line that breaks at days off (a line chart drops a single working day with no neighbour) |
| Heatmap steps | Tokens in `ChronoDesign/Components/HeatmapScale.swift`: the accent at 30, 50, 75 and 100% on the card; a test keeps neighbouring steps 1.3:1 apart in both themes |
| Files | PDF: one page, 1000 pt wide, the four cards in the current theme. Saved chart: that card, 760 pt wide, PNG at 2×. Both come from `ReportLayout` / `ChartImage`, not from the scrolling screen. JSON goes to the pasteboard, CSV, PDF and PNG through `.fileExporter` (no entitlement change) |
| Other modules | `ChronoCore/Fakes/PreviewFixtures+Analytics.swift` (16 weeks of sample history for previews and rendering tests) is new public API; `ReportEncoding.seconds` is public for the tests |

## Data portability (spec written 2026-12-06 without your review)

All decisions are in `spec/SPEC-data-portability.md`. The ones that depart from the design or need your approval:

| # | Decision |
|---|----------|
| portability D1 **!** | **Snapshots always go to `Application Support/Chrono/Backups` in the container; "Backup Destination … Change…" is not built.** A folder you choose would need access that survives a relaunch (a security-scoped bookmark). Apple's forum threads disagree on whether that needs the `files.bookmarks.app-scope` entitlement ([798402](https://developer.apple.com/forums/thread/798402)) and report bookmarks going stale ([779247](https://developer.apple.com/forums/thread/779247)). CLAUDE.md says to ask before changing entitlements and nobody could be asked, so entitlements are unchanged. Reveal in Finder, and Save a Copy… (a save panel, no lasting access) per snapshot, cover getting files out. Adding a chosen folder later is small once the entitlement is approved |
| portability D6 **!** | Restore is staged and applied at the **next launch** before the database opens; the old database is moved (never deleted) to `Replaced/` (never pruned, each restore keeps a full copy); a "Before restore" snapshot is made first and a failure of it stops the restore; the alert names that **everything** (entries, tags, schedule, settings, the running timer) is replaced. A staged file that fails is renamed `failed-restore-<date>.sqlite` so it isn't retried |
| portability D7 **!** | One file per export through the save panel; no "archive"; the button says "Export…" not "Generate Export Archive". SQLite exports the whole database and dims range and options |
| portability D8 **!** | **The JSON export format (`"format": "chrono-export"`, version 1) is new. CLAUDE.md says to ask before changing the export format, and I defined it: please review `spec/SPEC-data-portability.md` D8 and the fields of `ExportEncoder`.** CSV (D9) and Markdown (D10) are new too |
| portability D11 **!** | Encrypted Cloud Sync, end-to-end encryption, recovery key and NAS/WebDAV are not built (capability map interpretation 10) |
| portability D5 | The history doesn't show the entry count of each snapshot (reading it would open every file) |

Decisions made while building it:

- A snapshot is made with SQLite's online backup into a temporary name, switched to rollback-journal mode, verified read-only and only then renamed; a test proved that without this a WAL copy leaves a `-shm` beside it. `FileBackupStore` is an actor so two snapshots, a restore and a prune never overlap (advisor checkpoint A).
- "Restore from File…" copies a WAL-mode database's `-wal` along when it can be read, then folds it in. Inside the sandbox a file outside the container usually can't have its `-wal` read, so a database that wasn't checkpointed restores without its latest changes (or is refused when its main file holds nothing). Snapshots and the SQLite export are always self-contained.
- The newest snapshot is never pruned, so a long absence or a short "keep" can't leave you with none. Due time is measured from the newest automatic snapshot of any kind.
- A bug found by a test: Swift treats `"\r\n"` as one character, so a CSV field with a lone newline wasn't quoted. Fixed by checking scalars.
- The scheduler runs for the app's lifetime (also for in-memory launches, into a temporary folder emptied at each launch, D13); it sleeps to the next due time, never on a timer.
- **Quit hook (found by probing the running app) — uses a `DispatchSemaphore` (**!**, GCD):** the first version used `applicationShouldTerminate` → `.terminateLater` and replied from a main-actor task. In the probe the quit was started from inside a main-actor job (the restore's confirm), and the reply never came: the nested run loop did not run the main-actor job that would have replied. A quit started from ⌘Q in the menu may never have hung; I did not test that. Now the snapshot runs on a detached task while the main thread waits for it at most 5 s through a `DispatchSemaphore`, and Chrono returns `.terminateNow`, which works however the quit starts. **Departure:** foundation says structured concurrency only; B5 greps `DispatchQueue` only and doesn't see this, but it is GCD. Chosen because `applicationShouldTerminate` is synchronous and the wait has to block the main thread. Re-probed: the app exits by itself after confirm → stage → quit snapshot. If you prefer, drop On Quit and the wait goes away.
- A restored database brings back its running timer, counting from when it started (possibly days): the alert says so when the backup holds one. Not hidden, not changed.
- The restore alert closes at once on confirm and a late Cancel is ignored while staging, so it can't delete the staged file (advisor checkpoint C). Checkpoint A of the advisor also stood in for the plan review the goal asks for.
- D3: the scheduler re-evaluates when it wakes instead of subscribing to day changes (the Daily sleep already ends at midnight); the spec says so.
- Energy: no repeating timer is added; On Quit schedules nothing.

## Command palette (spec written 2026-12-06 without your review)

All decisions are in `spec/SPEC-command-palette.md`. The ones that depart from the design or need your approval:

| # | Decision |
|---|----------|
| palette D2 **!** | **No commands.** The toolbar says "Quick search or command…" but the palette only finds screens, tags and entries and goes there. Timer and entry commands have their own shortcuts, and starting a timer from a list would need the lunch and too-short questions in it. The toolbar wording is left as app-shell approved it |
| palette D4 **!** | No new store method: the palette reads all tags and entries when it opens (68 ms for 10,000 on GRDB) and filters in memory, with each candidate's text folded once (51 ms) so a keystroke costs 14 ms at worst. The list is a snapshot of the moment of opening |
| palette D1 **!** | A **sheet** on the main window (not a floating panel), blocked while any sheet, alert or file panel is attached to any window, and it blocks ⌘N, ⌘T, ⌘↩ and the editor commands while it is open. A change to **app-shell's contract** (written into `SPEC-app-shell.md` first): `ShellContent.sheet`, one more optional slot |
| palette D6 | Choosing an entry opens it in the **tracker's editor** (the screen then shows Timer), a tag opens Projects & Tags with its card in view (switching "Show Archived" on for an archived tag: a small change in **tags**, in `SPEC-tags.md` D14), a screen selects it. The action runs after the palette has finished closing, so two sheets never overlap |
| palette D3 | Screens are found by the sidebar name and the full title ("timer" and "tracker" both find Timer). Tags by name, code, description and type; entries by title, notes and tag names; case and accents ignored |

Decisions made while building it:

- **A bug the advisor found before it shipped:** `canPresent` first asked the *key window* whether it had a sheet. A sheet is itself the key window, so the check was true in exactly the cases it was there for (⌘K over the entry editor). It now asks every window; probed in the running app: blocked while the editor is open, allowed after it closes.
- **Esc, ↑ and ↓** use a local key monitor (the pattern of the Space key on the tracker) because a focused text field's editor can take those keys first; the same monitor gives the search field the focus when the sheet appears. Whether this works with the real field editor is unverified.
- **Probed in the running app (in-memory store, locked screen):** the sheet presents on the main window; choosing a screen closes it and then selects the route; choosing an entry while on Projects & Tags selects Timer and attaches the editor sheet.
- A choice still pending when the palette opens again is dropped, never run late (a sheet whose window closed never reports dismissal).
- Plan review by the advisor stands in for your approval: it found the modals-over-the-palette problem, Esc, untitled entries ("No title", the tracker's own word), pre-folding for speed and a concrete shell test.
- `tracker.screen.otherEditorIsOpen` is now composed (timeline's closure or the palette is open) in one assignment, not overwritten by a second one.
- **V1 modules are all built.** The 13 modules of the capability map are implemented; what has not happened is any of the by-hand checks in the "Left for you to check" list.

## Energy: the recording dot's pulse (2026-12-06, found while building `menu-bar`)

A change to `design-system`, outside any module's task list. CPU time of the Release build over 20 s, in memory:

| State | Before | After |
|---|---|---|
| No session | about 0 s | about 0 s |
| Session running, main window open | 2.28 s (11%) | 0.51 s (3%), but see below |
| Session running, main window closed | 2.09 s (10%) | 0.51 s (3%) |

The tracker's pulsing recording dot kept animating after the window was closed. It now pulses only while its window
can be seen (`ChronoDesign/Theme/WindowVisibility.swift`). The button glow loops too, but no screen uses it.

**Resolved (2026-12-06): the dot is held still.** The design wants a smooth pulse, QA2 allows at most one UI update per
second while a timer runs, and with the window visible the pulse cost about 8% of a core. You chose the third option
(keep, blink once a second, hold still). `StatusBadge` now draws a plain dot; `Motion.pulseDot`, `Opacity.pulseDotMinimum`,
`WindowVisibility.swift` (its only user) and their tests were removed, and `SPEC-design-system.md` says so. The button
glow (`pulseGlow`) stays; no screen uses it.

## Left for you to check

- **command-palette:** the "Unverified" list in `spec/SPEC-command-palette.md` (`PaletteFlowTests` now passes). Press ⌘K, type, use ↑/↓, Return and Esc; choose a tag, an archived tag (turn on Show Archived first and archive one), an entry; press ⌘K with the window closed; press ⌘K over an alert. Then decide whether "no commands" (D2) is what you meant by "command palette".

- **data-portability:** the "Unverified" list in `spec/SPEC-data-portability.md`: the UI flow now passes, but the **restore has never been run end to end in the real app** (it needs a real quit and relaunch, which was not done against your real database). Try it on a copy first: make a manual backup, change something, Restore, confirm the quit, reopen and look at `Replaced/` in the backup folder's parent. Also check the quit snapshot with On Quit and the save panels (exports, Save a Copy…). Then review the export formats (D8–D10). On Quit is worth a real quit with your real data: the probe ran against the in-memory store.

- **analytics:** the "Unverified" list in `spec/SPEC-analytics.md`: the navigation flow's analytics steps now pass, except the Export menu items (XCUITest can't see them); open ⌘3, hover the trend bars, choose each range, use Export (CSV and PDF open the save panel, Copy Raw JSON then paste somewhere) and Save as Image on each chart. Then look at the figures with your own data and ask whether they are what you meant by consistency and peak focus (D5, D6).

- **timeline:** the "Unverified" list in `spec/SPEC-timeline.md`: `TimelineFlowTests` now passes; drag a block-sized area on a past day with the mouse and check the sheet opens with those times; press ⌥− and ⌥= (⌥⇧= types +) with a day selected; look at the grid at 15 and 30 minutes.

- **UI flows could not check these:** the status item opens and closes the panel and Open Full Window works with the main window closed (menu-bar); the three Export menu items on Analytics; **VoiceOver on the segmented control** (a group of buttons now, not a picker) and on the analytics trend chart (one element, see the trade-off above). Listen to them.
- **menu-bar:** the "Unverified" list in `spec/SPEC-menu-bar.md`, most important first: ⌥Space from another app opens
  the panel and it takes typing.

- **tags:** drag a card onto another with the mouse, relaunch, and check the order stayed. Right-click a sidebar tag and try Start, Edit and Archive (the menu is built but no test opens it).
- **schedule, notifications:** with a real build, turn automation on, press Save, allow notifications, run a session and check a break reminder arrives (ad-hoc signing could get in the way; this is unverified). Then check the three actions of the idle notification.
- **schedule, idle and sleep:** run a session, leave the Mac untouched past the threshold, come back and answer the question. Repeat with the lid closed.
- **schedule, holidays:** choose your country and region and Save: it makes the first real request to `nagerholidays.com`.
- **schedule, energy:** with no session running, look at Chrono in Activity Monitor's Energy tab: it should be idle.
- **schedule, system settings button:** with notifications denied, check the card's button opens System Settings › Notifications.
