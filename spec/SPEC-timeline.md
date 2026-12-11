# Spec: timeline — V1

Status: implemented; the UI flow passes. See "Unverified" for what no test reaches.

Module id: `timeline` (capability map row 10). Depends on: `tracker`, `tags`, `schedule`, `app-shell`. Inherits `SPEC-foundation.md`; only differences and additions are written here.

Visual source of truth: `spec/stitch_macos_personal_time_tracker/chrono_weekly_timeline/`. Its `screen.png` renders the canvas and header blank, so `code.html` decides.

## Objective

See where the time went, day by day and week by week, and repair it: add what you forgot, fix what's wrong, spot what overlaps.

**In scope:** the Timeline screen (⌘2) with Day, Week and Month views, date navigation and Today; the hour grid with zoom, blocks with pause gaps, the running session, the current-time line, drag to create; overlap warnings; the tag legend as a filter; week figures against the target; the daily breakdown with target adjustment; entering days off (per day, and as ranges from the ▾ beside Add) and the Days Off card; Log Default Workday; the entry inspector with edit, duplicate and delete.

**Not in scope:** moving or resizing blocks by drag; undo; user-defined workday templates; charts over longer periods (`analytics`); export (`data-portability`); search (`command-palette`).

## Decisions

**!** marks a departure from the design or an earlier document. D10 also departs from the approved capability map's wording ("inspector drawer (edit, duplicate, pause list with add, edit, delete)"): pauses are listed in the inspector and added, edited and deleted in the editor sheet it opens.

| # | Question | Decision |
|---|---|---|
| D1 | Which day does time belong to? | **Figures:** the day the entry starts, like the footer, the tracker and tags (schedule D21), plus the running session. **Drawing:** a block that crosses midnight is cut at midnight and continues in the next column. So a column's total can differ from the height of its blocks on those days. The data is never split. |
| D2 | Week | The calendar week (`Calendar.firstWeekday`), as in `schedule`. The design shows Monday first; yours follows your Mac. Today moves on at each `DayChangeSource` change, for the app's lifetime: a window left open over midnight shows, and loads, the new day's week or month. |
| D3 | Hours shown **!** | All 24, scrolling, not the design's 08:00–20:00, so nothing can be outside the grid. It opens an hour before the core work window, or at the earliest block shown if that is earlier. Blocks are placed by wall-clock time (on a daylight-saving night the repeated hour overlaps itself). |
| D4 | Zoom | 15, 30 or 60 minutes per grid slot, 60 at first; it sets the grid height and the snap for dragging. Remembered. |
| D5 | Weekend | Each run of the calendar's weekend days is one narrow column showing their total: one at the right with a Monday-first week, two (one at each end) with a Sunday-first week. Click one to expand all; they also stay expanded while a weekend day has anything. |
| D6 | Pauses | Gaps in the block (map interpretation 1). A v1 entry, or one stored with an unplaced lunch deduction, has less active time than its drawn length and no gap: the block shows its active time. |
| D7 | Overlaps | Entries never overlap. **Saving makes room:** when an entry is created, edited, or committed from the timer, the entries it overlaps (touching is not overlapping) are changed in the same transaction by `EntryTrimming`: one the saved entry covers completely is **deleted**; one that sticks out at one end is **cut back** to the saved entry's edge; one that surrounds it is **split in two** (the later part is a new entry with the same title, notes and tags). Pauses the cut runs through are clipped, and a remainder with less active time than a timer may commit (`TimerRules.minimumCommittable`) is not kept. A running session is not touched while it runs; its entry makes room when it is committed, so no entry may be saved over the running session's span (D17, tracker D15). The saved entry always wins. Nothing asks first, and Chrono logs only counts. **Existing overlaps** are left as they are (no migration): they are still drawn side by side with a warning symbol, the inspector names the others, and figures count both, until one of them is edited. Restoring a backup replaces the data as it is and trims nothing. |
| D8 | Drag to create | Drag over empty space in one column: a "Log Time" ghost snapped to the zoom step, at least one step. Releasing opens the manual-entry sheet with those times; nothing is created until you save. The part after now is cut off; a drag entirely in the future does nothing. **Add** (D24) does the same from the keyboard. |
| D9 | Moving blocks | Not built. `SPEC-tracker.md` pointed "drag to move" here, but the approved capability map lists only drag-to-create. Times are changed in the editor. |
| D10 | The inspector | The design's card, read-only: tag, title, time range, active time, pauses, notes, overlaps; **Edit**, **Duplicate**, **Delete**. Edit (or double-click on a block) opens `tracker`'s editor sheet, which already edits everything including pauses. The design's "Save" button is not built: one editor, and no unsaved changes to lose by clicking another block. |
| D11 | Duplicate | Opens the manual-entry sheet with the title, tags and notes, starting where the original ends and as long as its drawn span; if that reaches past now, the same length ending now. Pauses aren't copied. Nothing is created until you save. |
| D12 | Delete | Asks first, as on the tracker. |
| D13 | The running session | A "LIVE" block from its start to now. Its inspector offers Edit (the session editor) and Discard (asks). |
| D14 | Filter | The legend lists the tags of the entries shown, with their time (an entry counts in full for each of its tags, as the sidebar and tags screen do). Click one to dim every other block; click again for all. One tag at a time, as on the tracker. Figures don't change. Blocks take the colour of their first tag in sidebar order; untagged blocks are muted. A block is drawn like a tag pill (tinted fill and border, text in the theme's primary colour), so any tag colour stays readable; dimming applies to fill and border, never the text. |
| D15 | Weekly metrics | The week holding the selected day: logged (D1), the week's target (sum of daily targets), and the change against the week before **up to the same moment** (a finished week compares whole weeks). The bar fills to logged ÷ target, split by tag in proportion to D14's figures, with the time of untagged entries as its own muted part (otherwise a little tagged time would colour the whole bar). The sparkline is logged time per day; the average is over the days with a target that have begun and aren't marked as days off (D23). |
| D16 | Daily breakdown | One row per day of that week with a target, with time or marked as a day off: day, date, logged, target (a marked day names its kind, D23). Click selects the day. − and + change that day's **target** by 15 minutes, 0 to 16 h, stored as `schedule`'s override (map interpretation 16). A changed day offers Reset. The buttons are disabled on vacation and sick days (the marker wins over an override, D23). ⌥− and ⌥+ do the same for the selected day, through a key monitor on this screen that leaves the keys alone while a text field or sheet has them (as tracker D7 does for Space): as menu or button shortcuts they would take the characters "–" and "±" out of every text field. |
| D17 | Log Default Workday | One button in the *Default Workday* card creates one entry on the selected day: from the core window's start to its end, titled with the default title (schedule D24), no tags. With the lunch rule on (`Automation.lunchApplies`: schedule D6, D9) it carries one `manual` pause from the lunch start for the deduction length (09:00–17:30 with 12:00–12:45 gives 7h 45m active), so the block shows a lunch gap. The configured window, lunch length and lunch start are used, and the button never reads the day's target. One atomic write through the entry store, then the new block is selected. **Only into free time:** enabled on a day with a target above 0 and no day-off marker, today or past, with no committed entry overlapping the span (touching is fine) and no running session overlapping it, so it never trims anything (D7). Otherwise it is disabled and says why ("This day hasn't begun.", "This isn't a working day.", "This day is marked as Vacation.", "This day already has entries.", "A timer is running over this time."). **Today:** the end is the lesser of the window's end and now rounded down to 5 min, the pause is kept only if it lies wholly inside, and a span under `TimerRules.minimumCommittable` says "Too early". Automation off: no pause. The rules are `DefaultWorkday.plan` in `ChronoCore/Timeline`. The card sits where the weekly-target presets of the old design were; "Quick Presets" remains only as the Schedule screen's weekly-target presets. |
| D18 | Day view | The week grid with one wide column. |
| D19 | Month view | Not designed. A calendar grid of the month: day number, logged time, whether the target was reached (a marked day shows its kind's symbol instead, D23), dots of up to three tags. Click opens that day in Day view. The side column keeps showing the week of the selected day. |
| D20 | Navigation | ‹ and › (⌘[ and ⌘], shortcuts of this screen's buttons, not app menu commands) move by day, week or month; Today returns. The selected day, view and filter are not saved; the screen opens on this week, and while today is selected it follows midnight. Selecting a block out of sight scrolls it into view; in the stacked layout (narrow window, side column under the grid) the page also scrolls back up to the grid when a block is selected or the view changes. |
| D21 | ⌘N | From any screen it shows the tracker with the sheet (tracker D15). **Add** here keeps you on the timeline and uses the selected day. **While the timeline's sheet is open, ⌘N, ⌥T and ⌘↩ do nothing**, as with the tracker's own sheet: they would drop what you typed or ask a question behind it. The sheet closes (like Cancel) when you leave the screen, so it can't stay open unseen. The tracker's sheet does the same. |
| D22 | Design extras | "GMT-7" shows the Mac's own time zone. Block subtitles show the first line of the notes. The design's "Off-Grid" weekend note is not built. |
| D23 | Days off | Marking is the **Day Off** menu in the Daily Breakdown header for the selected day: Mark as ▸ Vacation / Sick day / Time off in lieu, and Remove Day Off (schedule D27–D30 own the rules). Only a day that can be marked (schedule D28) offers it. Marking a day that already has entries asks first ("This day already has 2 entries. Mark it anyway?"); Remove never asks. The day's column header is muted, and an **all-day row** between the column headers and the hour grid, as in Outlook or Calendar, shows the kind's chip (symbol and name, "TOIL" short) across the day's column; the region's **public holidays** get a chip there too, named ("Christmas Day", flag symbol), whether or not they lower the target. The row is labelled "all-day" in the hour gutter and appears only when a shown day has a chip; the column of such a day is shaded down its whole height. A month cell names the holiday under the time; the breakdown row names the kind and the target ("0h" or "8h · TOIL"); the weekly average and the month cell skip marked days. The timeline reads kinds only from `DailyTargetService.statuses(in:)`, one call per shown range. Ranges are entered from the ▾ beside Add (D24). |
| D24 | Adding days off | The header's **Add** adds an entry (D8), and is disabled on a day that hasn't begun. Beside it a **▾** ("More to add") opens a menu: **Entry…**, a divider, **Vacation…**, **Sick day…** and **Time off in lieu…** with the kinds' symbols (schedule D27); the day-off items work on any day, so time off can be planned. (A pull-down with a primary action showed no arrow in the app's button style, so the menu would have been hidden.) ⌘N stays tracker's (D21) and is not shown there. A day-off item opens the **day-off sheet** with that kind chosen (a segmented control can change it) and From and To on the **selected day**; it says live "10 days will be marked · skips 4 (weekends) and Mon 3 Oct (public holiday)" and, when some of the days have entries, "3 of these days already have entries" (a warning; Add still works). **Add** writes at once (markers are data); days already marked take the new kind. The rules are schedule's (D28, D30, `planDaysOff(in:)`). The sheet is an editor sheet for D21: while it is open ⌘N, ⌥T and ⌘↩ do nothing, and it closes when you leave the screen. |
| D25 | Days Off card | In the side column under the Daily Breakdown, for the **year of the selected day** ("Days Off · 2026"): that year's merged ranges (schedule D30's rows), each with a remove button that doesn't ask (as Remove Day Off), then that year's counts by kind ("Vacation 14 · Sick 2 · TOIL 1"). A row's dates select its first day. A range across New Year is listed in each year with that year's days, and removing it there removes only those. Without any: "No days off in 2026". It follows the markers of the shown year (`DailyTargetService.observeStatuses(in:)`), and moving to another year shows that year's. |

Named constants (NFR MN2) live in `TimelineLimits`: zoom steps, override step 15 min, 3 month dots.

## Domain (`ChronoCore/Timeline`, pure and `Sendable`)

| Type | Answers |
|---|---|
| `TimelineSpan` | the days a view shows for a selected day; previous and next; the title's dates |
| `TimelineLayout` | per day: blocks cut at midnight, their pause gaps, side-by-side lanes and who overlaps whom (D1, D6, D7) |
| `WeekSummary` | logged, per day, per tag, target, change against the week before, average (D14–D16, D23) |
| `DefaultWorkday` | what Log Default Workday creates, or why it can't (D17) |
| `EntryPlacement` | dragged span (snap, minimum, future cut), duplicate span, the slot Add opens on a past day (D8, D11) |
| `MonthSummary` | per day: logged, target reached, day off, tags (D19, D23) |

## View models and views (`ChronoFeatures/Timeline`)

- `TimelineViewModel`: view, selected day, filter, selected block, zoom; follows entries (the shown days and the week before the selected one), session, tags and day statuses; logs the default workday; marks and unmarks days off; adjusts and resets overrides; opens editors; deletes. One instance for the app's lifetime.
- `DaysOffViewModel` (moved from `ChronoFeatures/Schedule/`): the day-off sheet (kind, From and To, preview, Add) and the Days Off card of the selected day's year (D24, D25).
- Views: `TimelineScreen`, header with Add and its ▾ menu, hour grid with day columns and blocks, month grid, legend, metrics, breakdown, Days Off, default-workday and inspector cards, the day-off sheet.
- **Changes to `tracker`:** `EntryEditorViewModel` accepts a prefilled new entry (times, title, tags, notes); `TrackerCommands` asks one shared "is an editor open?" check instead of looking only at the tracker's sheet (D21).

No migration, no new store method expected, no new package. Swift Charts (part of macOS) draws the sparkline.

## Testing Strategy (additions)

| Level | Covers |
|---|---|
| Rules | spans and navigation across month and year ends; layout: midnight cut, gaps, lanes for chains and nests, touching entries; summaries incl. same-moment comparison and day off; every placement edge (midnight, now, empty day) |
| View model | on the fakes with a manual clock: navigation, filter, selection after delete, Log Default Workday (each enabled and disabled reason, atomic write with pause and default title, double click), the Day Off menu, the ▾ menu's kinds, the day-off sheet (From and To on the selected day, preview with skips and the entries warning, Add writes once), the Days Off card (rows and counts of the selected year, a range across New Year, remove), override steps and limits, editor prefill; app commands while either sheet is open |
| Keys | ⌥− / ⌥+ with real events: they act on the screen and stay with a focused text field |
| Contrast | `ChronoDesign`: primary text on a tinted block in both themes, for the lightest and darkest tag colours |
| Rendering | week, day, month, empty, overlap, running; inspector; Days Off card (empty and full) and the day-off sheet; both themes |
| Performance | a week and a month among 10,000 entries |
| UI flow | ⌘2, log the default workday on a past day, select its block, open and save the editor, switch to Month and back; ▾ ▸ Vacation… on the selected working day, see its Days Off row, remove it; accessibility audit |

## Implementation notes

- **Block style:** `ChronoDesign.BlockSurface`: tag colour at the pill's 20% tint, 8% when dimmed, selected and LIVE with a 2 pt accent border and the same fill. All block text is `textPrimary`. `BlockSurfaceTests` checks it on white, black, yellow, the accent and `textMuted` as tag colours, on the real canvas, in both themes, for every fill used. Secondary and muted text on a tinted block do **not** reach 4.5:1 on all surfaces (secondary 3.4–4.0 on `surfaceContainer`, muted 2.5–3.1), so blocks use neither; the subtitle is primary too.
- **Redraw:** the grid and side cards redraw once a minute (`TimelineView(.everyMinute)`); only the LIVE clock ticks by the second, and only while running. Idle Release build with the timeline open: 0.01 s CPU per 20 s; with a running session 0.25 s.
- **The grid** opens by an explicit scroll position (`ScrollPosition(y:)`); `scrollTo` from `onAppear` didn't move it. The month is a plain `Grid` (a `LazyVGrid` left a row out of the drawing).
- **Changes to `tracker`:** `EntryPrefill` and `EntryEditorViewModel(prefill:)`; `TrackerScreen` closes its sheet when it disappears (as the timeline does), and `presentNewEntry`/`presentTagPicker` refuse while the tracker's own sheet is open. `App/TimelineWiring.swift` adds the timeline's `isEditorOpen` as a window hold (app-shell "Window holds"), so the shell refuses ⌘N, ⌥T and ⌘↩ while it is open; probed in the running app that ⌘N with the timeline's sheet open stays on the timeline and the tracker gets no editor.
- **Strings** shared with other modules moved to `SharedStrings` ("View", "Quick Presets", the latter for the Schedule screen's weekly-target presets).
- **Coverage:** `TimelineViewModel.swift` 96.9%, `TimelineEditingViewModel.swift` 92.2%. `TimerControlsViewModel+Questions.swift` (tracker) sits outside the ≥ 90% gate and rule B14, which match only files ending in `ViewModel.swift`.
- **Measured:** a week (98 blocks) arrives and lays out in 7 ms, a month (434 blocks) in 11 ms, among 10,000 entries (budgets 100 and 150 ms).

**Unverified** (no test reaches these; check by hand):

1. Drag to create with a real mouse (the span maths and the sheet are tested; the gesture is not).
2. ⌥− / ⌥+ in the running app (tested with real events on a window that is never shown).
3. Double-click on a block opens the editor; the inspector scrolls into view on selecting a block (side column).
4. How the grid looks at 15 and 30 minutes, and with the LIVE block at the current time (drawn only in the gallery, which is scrolled to the morning).

## Success Criteria

1. ⌘2 shows this week with today selected; ‹ › and ⌘[ ⌘] move by the view's unit; Today returns.
2. Entries appear at their times with titles; pauses are gaps; an entry across midnight is drawn in both columns and counted on its start day.
3. Overlapping entries sit side by side, marked, and the inspector names the others.
4. Dragging 14:00–16:30 on an empty past area opens the sheet with those times; saving adds the block; Cancel adds nothing.
5. Clicking a block fills the inspector; Edit changes it (including pauses); Duplicate and Delete (asks) work; the running session shows as LIVE.
6. Clicking a legend tag dims the other blocks and leaves the figures alone.
7. Metrics, breakdown and average follow D15–D16; + and − change the day's target everywhere it is shown (footer, tracker) and Reset restores it.
8. On a past workday without entries, Log Default Workday creates 09:00–17:30 with a 12:00–12:45 pause (7h 45m), titled "Work", and selects it; on a day with entries, a day off, tomorrow, or today while a timer runs, it is disabled with the reason; today at 10:32 it ends 10:30. Marking a day as vacation, sick or TOIL shows its chip and breakdown text; Remove restores the target within 1 s; the average skips marked days.
9. Clicking **Add** adds an entry as before; the ▾ beside it lists Entry…, Vacation…, Sick day… and Time off in lieu…. With Monday 3 Aug selected, Vacation… opens the sheet with Vacation and From and To on 3 Aug; To 14 Aug reads "10 days will be marked · skips 4 (weekends)"; Add shows the chips within 1 s. The Days Off card lists the selected year's ranges and counts and switches with the year; removing a range restores its targets within 1 s. With the day-off sheet open, ⌘N, ⌥T and ⌘↩ change nothing.
10. The month grid shows per-day figures and opens a day.
11. A week's data arrives within 100 ms and a month's within 150 ms in a database of 10,000 entries.
12. With the timeline's sheet open, ⌘N, ⌥T and ⌘↩ change nothing; ⌥− and ⌥+ type their characters in a text field.
13. `make check-task` green; `ChronoCore` coverage ≥ 95%, view-model files ≥ 90%; catalog, typed identifiers, previews and rendering in both themes; blocks and controls labelled for VoiceOver; no new boundary or floor finding.

## Open Questions

None.
