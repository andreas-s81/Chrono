# Spec: tracker — V1

Status: implemented; the UI flow passes.

Module id: `tracker` (capability map row 8). Depends on: `timer-core`, `schedule`, `tags`, `app-shell`. Inherits `SPEC-foundation.md`; only differences and additions are written here.

Visual source of truth: `spec/stitch_macos_personal_time_tracker/chrono_active_tracker_today/` and `…_tokyo_night/`. Their `screen.png` renders the hero card faded out, so `code.html` decides. The editor sheet follows the "New Manual Entry" sheet in `chrono_weekly_timeline/code.html`.

## Objective

The screen you work from: start, pause and log the timer without leaving the keyboard, see how today is going, and fix what was logged wrong.

**In scope:** two additions to `timer-core` (D2, D19); the Live Tracker screen (hero, KPI tiles, today's log, shortcut bar); the app's timer actions (menu items, ⌘↩, Space, ⌥T, ⌘N) and the recording dot on Timer; the lunch-deduction question at commit; manual entries; the editor for entries and for the current session, including pauses.

**Not in scope:** other days than today in the log (`timeline`); drawing pauses, overlap warnings, duplicate (`timeline`); the menu-bar popover (`menu-bar`); export (`data-portability`); search (`command-palette`); undo.

## Decisions

| # | Question | Decision |
|---|---|---|
| D1 | Which day does something belong to? | The day it **starts** (schedule D21): today's log, the three tiles and the subtotals count entries that start today, plus the current session if it started today. A session that started yesterday still runs in the hero but isn't counted today. An entry that is logged and starts on another day (a session whose start was moved back, or one left running overnight) isn't in today's log either, so the screen says where it went ("Logged on Sat 5 Dec, 17:36 – 20:58 (…)") until you dismiss it or start the next session. |
| D2 | "+38m vs yesterday pace" | Logged today minus what yesterday's entries had logged **by the same time of day**. Yesterday means the calendar day before, working day or not. With nothing logged by then: "Nothing by this time yesterday". The sum needs an entry's active time up to a moment, which is timer maths, so it is **added to `timer-core`** (`TimerRules.activeDuration(of entry:, upTo:)`, `SPEC-timer-core.md` updated first): the time up to the moment less the pauses up to it, never more than the entry's active time. |
| D3 | Work Sessions (interpretation 5) | The number of today's **committed** entries (manual ones too) and their mean active time. One dash per session, at least 4 dashes shown, at most 12. Dashes aren't tag-coloured: that would change a design-system component. |
| D4 | Daily Target tile | `DailyTargetService.target(today)`. Percent = logged / target; `ProgressRing` as it is (past 100% it draws its overflow arc), the target in its centre. Below: "36m remaining for 6h goal", or "36m past your 6h goal". Target 0: "—", "Day off", empty ring. **The design shows an 8h goal beside "Logged Today" and a 6h goal on this tile; Chrono has one daily target and uses it for both.** |
| D5 | Work item field | While a session exists it is the session's title, written on Return, when the field loses focus, and before any timer command, not on every keystroke. While idle it is a draft; Return or Start starts with it. A title changed elsewhere replaces the field only if you haven't typed since. Cut at 500 characters. |
| D6 | Tag chips and ⌥T | Chips: the draft's tags, then other unarchived tags in sidebar order, up to 5 in all; click toggles. "+ Tag" and ⌥T open a picker with a search field and every unarchived tag; Return toggles the first match; Esc closes. No creating tags in the picker: "New Tag…" opens the tags sheet (⌘T). ⌥T stays a menu shortcut: it must work while the title field has focus, which a key monitor would not allow, so "†" can't be typed in the main window, and with an editor sheet open the key does nothing. |
| D7 | Space | Starts when idle, otherwise pauses or resumes. Only on the tracker screen and only while no text field, picker, sheet or alert has focus; elsewhere Space types or does what macOS does. The work-item field must not grab focus when the screen appears. A button focused with the keyboard must not toggle a second time. |
| D8 | Log Entry (⌘↩) | Commits. What happens about lunch is `schedule`'s `lunchDecision` (schedule D34): on `.ask` it asks first: **Deduct 45m** / **Keep Full Time** / **Cancel** (`TimerService.commit(lunch:)`: the deduction is added to the entry as a pause, placed as schedule D9 says); on `.deduct` (Auto-deduct) it commits with that pause and asks nothing. A session too short to keep asks **Discard** / **Keep Running**. The entry ends when you answer. The questions are attached to the main window's root (like the idle question), so ⌘↩ works from every screen without switching. |
| D9 | Discard | From the current session's "…" menu, with a confirmation. The hero has no Discard button, as in the design. |
| D10 | Day blocks | Morning (before 12:00), Afternoon (12:00–17:59), Evening (from 18:00), by start time. Latest block first, latest entry first. Subtotals count what the filter shows. The current session is the top row of its block. |
| D11 | Filters | "All" plus one chip per tag used today. A chip filters the log only, not the tiles. The chosen filter isn't saved; it falls back to All when its tag no longer appears. |
| D12 | The export icon | The design's "Export CSV" button on the log opens Backup & Export (⌘E) instead of exporting by itself. No second export path. |
| D13 | Row actions | Resume (the play button; starts a new session with that title and tags, switching per timer-core D2), Edit, and "…" with Edit, Resume, Delete. Delete asks first. **No undo in V1**: `persistence` and `timer-core` left undo to this module (and `timeline`) and I did not build it. |
| D14 | Editor | One sheet for a new manual entry, a committed entry and the current session. Changes apply on Save; Cancel and Esc drop them. Entries: title, tags, start, end, notes, pauses; active time is shown, computed, not typed. Pause and time rules are `PauseEditing`'s; nothing here repeats timer maths. Current session: title, tags, notes, start and finished pauses (not the end: it ends when logged); a start that is in the future, or after the open pause of a paused session, is refused with the reason; a start that puts the session over committed entries shows "Entries overlapped: 2. They will be cut or removed when you log this session." (timeline D7) and is still allowed; if the session ended meanwhile, Save says so and changes nothing (D19). |
| D14a | Moving the start from the hero | The hero shows "Started 10:05" as a menu: **Earlier by 5, 10, 15, 30 min**, **Later by 5 min** (`TrackerLimits`), and **Set exact time…** (the session editor). Items that timer-core D12 would refuse are disabled. The typed title is saved first, because the session is named by its start. The same overlap warning shows beside it, and a second line names the earliest overlapped entry with its day and times (a committed entry on another day isn't in today's log, so the count alone is confusing). The count never includes the session being edited: only committed entries. The menu bar's popover has no start edit. |
| D14b | Date and times in the editor | One **Date** field (the standard macOS date field, its calendar popover on click), then **Start Time** and **End Time** as time-only fields (typed or stepped: macOS has no time popover, and the HIG's graphical clock face takes too much room). Changing the date moves the start, and on an entry the end and the pauses, by whole days with their times kept. The end is the first moment at that time after the start: an end time earlier than the start is the next day, marked "+1 day". An entry of 24 h or more shows its end as date and time. A session shows Date and Start Time only. |
| D15 | New manual entry (⌘N) | Defaults: ends now rounded down to 5 minutes, starts 30 minutes before, **not before today's midnight**; if that leaves under 5 minutes, midnight to now. No tags. Must end after it starts, not later than now, and last at least `TimerRules.minimumCommittable`. Overlapping other entries is allowed, **but no entry may be saved over the running session's span** (D15a). ⌘N from any screen shows the tracker with the sheet. |
| D15a | Running session in the way | Timeline D7 trims or deletes entries when the session is committed, so an entry saved over a running session would later be cut. The editor (new entry, drag-to-create, duplicate and ⌘N alike) therefore refuses a span that overlaps the running session's, with "A timer is running over this time. Log it or stop it first." beside the times (`ManualEntryProblem.overRunningSession`), and re-reads the session when saving, so one that starts while the sheet is open is found. An already committed entry that lies over the session may still be edited (its title, tags, notes); only moving its times into the session's span is refused. **⌘N while a session runs:** the usual default (ending now) would always lie inside the session, so the default ends where the session starts: end = the session's start rounded down to 5 min, start 30 min before, not before today's midnight. If that leaves under 5 minutes, or the session started before today's midnight, the form opens with D15's default and shows the refusal. Overlap with committed entries stays allowed. |
| D16 | Row's second line | "14:18 – 15:02", then the first line of the notes if there are any. "– Present · In Progress" or "· Paused" for the current session. The design's "billable/internal" labels are not built (no money features). |
| D17 | Shortcut bar | Space Toggle timer · ⌘↩ Log session · ⌘N New entry · ⌥T Tags. The design's "Cloud Sync" status is not built (interpretation 10). |
| D18 | Recording dot | On Timer in the sidebar: accent while running, muted while paused, the clock symbol when idle. |
| D19 | Acting on the right session | The editor, the commit questions and the work-item field name the session they were opened on, and `timer-core` refuses to act on another (`SPEC-timer-core.md`, "Guarding against a stale view"). The editor's Save is one command, not several. An answer or edit for a session that has ended changes nothing and says so. While building this I found that `timer-core` did not really run commands one at a time; fixed there too. |

Constants (NFR MN2) are named in `TrackerLimits` (`ChronoCore/Tracker`): block boundaries 12:00 and 18:00, dashes 4 to 12, chips 5, manual entry 30 min long and rounded to 5 min.

## Domain (`ChronoCore/Tracker`, pure and `Sendable`)

| Type | Answers |
|---|---|
| `DayLog` | today's rows from entries and the session: blocks, order, subtotals, tag filter (D1, D10, D11) |
| `DayStats` | logged today, yesterday-by-now delta, session count and average, target progress (D2–D4) |
| `ManualEntry` | defaults and validation of a new entry (D15) |

## View models and views (`ChronoFeatures/Tracker`)

- `TimerControlsViewModel` — **one instance for the app's lifetime**: follows the session; start, pause/resume, log (with D8's questions), discard, resume entry, the work-item draft and tags. The tracker screen, the menu commands, the question alerts and the recording dot use it. (`menu-bar` depends on `timer-core`, not on this module; its spec decides how it reads and commands the timer.)
- `TrackerViewModel` — the screen: follows today's and yesterday's entries, tags and today's target; blocks, tiles, filter, delete, which sheet is open.
- `EntryEditorViewModel` — the editor (D14, D15).
- Views: `TimerQuestionsAlert` (the alerts of D8), `TrackerScreen`, `HeroCard`, `TagChips` and `TagPicker`, `TrackerTiles`, `DayLogList`, `EntryRow`, `EntryEditorSheet`, `ShortcutBar`, `RecordingDot`.
- Clocks use `TimelineView(.periodic(by: 1 s))` only while running, and the clock's accessibility value changes by the minute (NFR QA6).

**Launch argument for UI tests:** `-ChronoSeedSessionMinutes N`, honoured only with `-ChronoInMemoryStore YES`, starts with a session N minutes old, so a flow can log one without waiting out the minimum.

**Wiring (`App/`):** builds the three with the one `TimerService` from `Startup`; fills `screens[.tracker]` and `leadingIndicators[.tracker]`; registers `toggleTimer` (title Start / Pause / Resume), `commitTimer` (enabled with a session), `focusTagInput` and `newEntry`, and re-registers when the session changes. Sidebar "Start" on a tag (tags D14) is unchanged.

## Testing Strategy (additions)

| Level | Where | Covers |
|---|---|---|
| Rules | `ChronoCoreTests/Tracker`, `Timer` | `activeDuration(of:upTo:)` (before, inside a pause, past the end, an entry with unplaced time); `DayLog` blocks, order, subtotals, filter, running and started-yesterday sessions; `DayStats` (D2–D4, day off, no yesterday); `ManualEntry` defaults around midnight and every refusal |
| View models | `ChronoFeaturesTests/Tracker` | on the fakes with a manual clock: criteria 1–3, 6–10, 13 |
| Rendering | `ChronoFeaturesTests` | screen (idle, running, paused, sample day, empty), editor in its three modes, both themes |
| Performance | `ChronoDataTests` | criterion 11 on GRDB |
| UI flow | `AppUITests/TrackerFlowTests` | the core loop, below |

**UI flow budget.** Foundation allows 10 flows; 6 exist. `tracker` adds **one**, with an accessibility audit: with a seeded session, type a title containing a space into the work-item field and check the timer did not toggle; move focus off the field, press Space, check it paused, and again that it resumed; ⌘N, save the defaults (the hour before the session, so no entry is cut back), check its row appears; ⌘↩ and check the hero is idle; press Space and check it started and a third row appears; open a row in the editor and cancel. Reserved: `timeline` 1, `data-portability` 1, `command-palette` 1. `menu-bar` and `analytics` extend existing flows.

## Boundaries (differences)

- **Always:** change the session only through `TimerService`; ask `DailyTargetService` for the target and `ScheduleSettings.automation.lunchDecision` about lunch; edit pauses only through `PauseEditing`/`TimerService`.
- **Never:** deduct, delete or discard without a click that says so; a migration (the module needs none).

## Success Criteria

1. Idle: clock 00:00:00, "Idle", Start enabled, Log Entry disabled. Return in the field, Start or Space starts a session with the typed title and chosen tags; the clock runs and the sidebar dot appears.
2. Space and the menu's Pause/Resume pause and resume; a paused clock stands still and says "Timer paused". Typing spaces in the work-item field or the picker never toggles the timer.
3. Log Entry on a 6 h session without breaks asks about 45m; "Deduct" logs 5h 15m, "Keep" 6h, "Cancel" changes nothing. With a 45 min pause, or automation off, nothing is asked. A session shorter than the minimum offers Discard.
4. With the sample day (three entries and one running session) the log shows Afternoon above Morning with subtotals; filtering by a tag leaves only its rows and subtotals.
5. Tiles: logged today equals the footer's value (same `LoggedTime` rule); the delta follows D2 (an entry straddling the cut-off counts only up to it); sessions "3 completed" with their average; target percent, remaining, past and day-off texts.
6. ⌘N from Timeline opens the tracker with the sheet; with the clock at 14:07 the defaults are 13:35–14:05, and saving 09:00–10:30 adds a row of 01:30:00; at 00:12 the default starts at midnight, not yesterday; an end before the start, in the future, or an entry under a minute can't be saved and says why.
7. Editing an entry: moving its start past a pause clips the pause; adding a pause inside reduces active time by its length; overlapping pauses are refused; Cancel changes nothing. Delete asks, then the row is gone.
8. Editing the current session adds and removes pauses and changes title, tags and notes; if it was logged meanwhile, Save changes nothing and says so.
9. Resume on a past row starts a new session with its title and tags and keeps a running one as an entry.
10. The menu items are enabled and titled by state, also while another screen is shown.
11. The screen's data arrives within 100 ms for a day with 50 entries in a database of 10,000.
12. `make check-task` green; `ChronoCore` coverage ≥ 95%, each view-model file ≥ 90%; strings in the catalog, identifiers typed; previews and rendering tests in both themes; no new boundary or floor finding.
13. With a session started 14:00 and the clock at 14:40, ⌘N opens 13:30–14:00; with one started 00:02 it opens with D15's default and the refusal. A manual entry 13:45–14:15 is refused with the reason and nothing is stored; 13:45–14:00 saves. A session that starts while the sheet is open is found at Save. Editing the title of a committed entry over the session works; moving its end onto the session does not.

## Out of Scope (Deferred)

- **Undo** of delete, commit or discard (D13).
- **Creating tags inside the picker** (D6) and **tag-coloured session dashes** (D3).
- **Other days** in the log, duplicate, overlap warnings, drag to move (`timeline`).
- **A remembered log filter** (D11).

## Implementation notes

- **D7, Space:** a local `NSEvent` monitor in the tracker screen (`SpaceKeyMonitor`), not SwiftUI `onKeyPress`. `onKeyPress` only fires while keyboard focus is inside the screen, so Space would stop working after a click on the sidebar or empty space; a bare-Space `keyboardShortcut` would take spaces out of text fields. Proven with real events in `TrackerKeyboardTests`.
- **While the editor sheet is open**, ⌘N, ⌥T and ⌘↩ do nothing: they would replace typed changes or ask a question behind the sheet.
- **`-ChronoSeedSessionMinutes`** writes the session straight to the in-memory `ActiveSessionStore`, since `TimerService` cannot start in the past. It is the one place a session is not changed through `TimerService`, and it is unreachable with the real database.
- **Tiles:** all three have the ring's footer height; each is read by VoiceOver as one element including its footnote (`StatTile` alone reads only title and value).
- **Measured:** the screen's data for a day with 63 rows in about 10,000 entries arrives in 5 ms (budget 100 ms).
- **Added for `timeline`:** `EntryPrefill` and `EntryEditorViewModel(prefill:)` open a new entry with times, title, tags and notes; another screen's sheet holds the window (app-shell "Window holds"), so ⌘N, ⌥T and ⌘↩ do nothing while *any* sheet is open. The tracker's sheet closes (like Cancel) when you leave the screen, so it can't stay open unseen and block them; it holds the window only while the tracker is shown.

## Open Questions

None.
