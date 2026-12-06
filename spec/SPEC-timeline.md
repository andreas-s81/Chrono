# Spec: timeline — V1

Status: implemented 2026-12-06, written autonomously, **pending your review**. Nothing here was approved by you. The UI flow has not run yet (screen locked): see "Unverified".

Module id: `timeline` (capability map row 10). Depends on: `tracker`, `tags`, `schedule`, `app-shell`. Inherits `SPEC-foundation.md`; only differences and additions are written here.

Visual source of truth: `spec/stitch_macos_personal_time_tracker/chrono_weekly_timeline/`. Its `screen.png` renders the canvas and header blank, so `code.html` decides.

## Objective

See where the time went, day by day and week by week, and repair it: add what you forgot, fix what's wrong, spot what overlaps.

**In scope:** the Timeline screen (⌘2) with Day, Week and Month views, date navigation and Today; the hour grid with zoom, blocks with pause gaps, the running session, the current-time line, drag to create; overlap warnings; the tag legend as a filter; week figures against the target; the daily breakdown with target adjustment; quick presets; the entry inspector with edit, duplicate and delete.

**Not in scope:** moving or resizing blocks by drag; undo; editable or user-defined presets; charts over longer periods (`analytics`); export (`data-portability`); search (`command-palette`).

## Decisions (made without you, review these)

**!** marks a departure from the design or an earlier document. D10 also departs from the approved capability map's wording ("inspector drawer (edit, duplicate, pause list with add, edit, delete)"): pauses are listed in the inspector and added, edited and deleted in the editor sheet it opens.

| # | Question | Decision |
|---|---|---|
| D1 | Which day does time belong to? | **Figures:** the day the entry starts, like the footer, the tracker and tags (schedule D21), plus the running session. **Drawing:** a block that crosses midnight is cut at midnight and continues in the next column. So a column's total can differ from the height of its blocks on those days. The data is never split. |
| D2 | Week | The calendar week (`Calendar.firstWeekday`), as in `schedule`. The design shows Monday first; yours follows your Mac. Today moves on at each `DayChangeSource` change, for the app's lifetime (revision 3, 2026-12-06): a window left open over midnight shows, and loads, the new day's week or month. |
| D3 | Hours shown **!** | All 24, scrolling, not the design's 08:00–20:00, so nothing can be outside the grid. It opens an hour before the core focus window, or at the earliest block shown if that is earlier. Blocks are placed by wall-clock time (on a daylight-saving night the repeated hour overlaps itself). |
| D4 | Zoom | 15, 30 or 60 minutes per grid slot, 60 at first; it sets the grid height and the snap for dragging. Remembered. |
| D5 | Weekend | Each run of the calendar's weekend days is one narrow column showing their total: one at the right with a Monday-first week, two (one at each end) with a Sunday-first week. Click one to expand all; they also stay expanded while a weekend day has anything. |
| D6 | Pauses | Gaps in the block (map interpretation 1). A v1 entry or a lunch deduction has less active time than its drawn length and no gap: the block shows its active time. |
| D7 | Overlaps | *Revised 2026-12-06 (change request): entries no longer overlap.* **Saving makes room:** when an entry is created, edited, added by a preset, or committed from the timer, the entries it overlaps (touching is not overlapping) are changed in the same transaction by `EntryTrimming`: one the saved entry covers completely is **deleted**; one that sticks out at one end is **cut back** to the saved entry's edge; one that surrounds it is **split in two** (the later part is a new entry with the same title, notes and tags). Pauses the cut runs through are clipped, and a remainder with less active time than a timer may commit (`TimerRules.minimumCommittable`) is not kept. A running session is not touched while it runs; its entry makes room when it is committed. The saved entry always wins. Nothing asks first, and Chrono logs only counts. **Existing overlaps** are left as they are (no migration): they are still drawn side by side with a warning symbol, the inspector names the others, and figures count both, until one of them is edited. Restoring a backup replaces the data as it is and trims nothing. |
| D8 | Drag to create | Drag over empty space in one column: a "Log Time" ghost snapped to the zoom step, at least one step. Releasing opens the manual-entry sheet with those times; nothing is created until you save. The part after now is cut off; a drag entirely in the future does nothing. "Add Entry" does the same from the keyboard. |
| D9 **!** | Moving blocks | Not built. `SPEC-tracker.md` pointed "drag to move" here, but the approved capability map lists only drag-to-create. Times are changed in the editor. |
| D10 **!** | The inspector | The design's card, read-only: tag, title, time range, active time, pauses, notes, overlaps; **Edit**, **Duplicate**, **Delete**. Edit (or double-click on a block) opens `tracker`'s editor sheet, which already edits everything including pauses. The design's "Save" button is not built: one editor, and no unsaved changes to lose by clicking another block. |
| D11 | Duplicate | Opens the manual-entry sheet with the title, tags and notes, starting where the original ends and as long as its drawn span; if that reaches past now, the same length ending now. Pauses aren't copied. Nothing is created until you save. |
| D12 | Delete | Asks first, as on the tracker. |
| D13 | The running session | A "LIVE" block from its start to now. Its inspector offers Edit (the session editor) and Discard (asks). |
| D14 | Filter | The legend lists the tags of the entries shown, with their time (an entry counts in full for each of its tags, as the sidebar and tags screen do). Click one to dim every other block; click again for all. One tag at a time, as on the tracker. Figures don't change. Blocks take the colour of their first tag in sidebar order; untagged blocks are muted. A block is drawn like a tag pill (tinted fill and border, text in the theme's primary colour), so any tag colour stays readable; dimming applies to fill and border, never the text. |
| D15 | Weekly metrics | The week holding the selected day: logged (D1), the week's target (sum of daily targets), and the change against the week before **up to the same moment** (a finished week compares whole weeks). The bar fills to logged ÷ target, split by tag in proportion to D14's figures, with the time of untagged entries as its own muted part (otherwise a little tagged time would colour the whole bar). The sparkline is logged time per day; the average is over the days with a target that have begun. |
| D16 | Daily breakdown | One row per day of that week with a target or with time: day, date, logged, target. Click selects the day. − and + change that day's **target** by 15 minutes, 0 to 16 h, stored as `schedule`'s override (map interpretation 16). A changed day offers Reset. ⌥− and ⌥+ do the same for the selected day, through a key monitor on this screen that leaves the keys alone while a text field or sheet has them (as tracker D7 does for Space): as menu or button shortcuts they would take the characters "–" and "±" out of every text field. |
| D17 **!** | Quick presets | "+45m Review", "+1.25h Audit", "+30m Sync", "+1h Docs" create an entry with that title and length on the selected day at once, and select it. **Today:** it ends now (not before midnight). **A past day:** it starts where that day's last entry ends, or at the core focus window's start on an empty day. Disabled on a future day. The buttons write the length in the app's duration format ("+1h 15m Audit", not the design's "+1.25h"). The map says "ending now or at the end of the last entry"; ending there would put it on top of that entry. |
| D18 | Day view | The week grid with one wide column. |
| D19 | Month view | Not designed. A calendar grid of the month: day number, logged time, whether the target was reached, dots of up to three tags. Click opens that day in Day view. The side column keeps showing the week of the selected day. |
| D20 | Navigation | ‹ and › (⌘[ and ⌘], shortcuts of this screen's buttons, not app menu commands) move by day, week or month; Today returns. The selected day, view and filter are not saved; the screen opens on this week, and while today is selected it follows midnight. Selecting a block out of sight scrolls it into view; in the stacked layout (narrow window, side column under the grid) the page also scrolls back up to the grid when a block is selected or the view changes. |
| D21 | ⌘N | From any screen it shows the tracker with the sheet (tracker D15). "Add Entry" here keeps you on the timeline and uses the selected day. **While the timeline's sheet is open, ⌘N, ⌥T and ⌘↩ do nothing**, as with the tracker's own sheet: they would drop what you typed or ask a question behind it. The sheet closes (like Cancel) when you leave the screen, so it can't stay open unseen. The tracker's sheet does the same. |
| D22 **!** | Design extras | "GMT-7" shows the Mac's own time zone. Block subtitles show the first line of the notes. The design's "Off-Grid" weekend note is not built. |

Named constants (NFR MN2) live in `TimelineLimits`: zoom steps, override step 15 min, preset list, 3 month dots.

## Domain (`ChronoCore/Timeline`, pure and `Sendable`)

| Type | Answers |
|---|---|
| `TimelineSpan` | the days a view shows for a selected day; previous and next; the title's dates |
| `TimelineLayout` | per day: blocks cut at midnight, their pause gaps, side-by-side lanes and who overlaps whom (D1, D6, D7) |
| `WeekSummary` | logged, per day, per tag, target, change against the week before, average (D14–D16) |
| `EntryPlacement` | dragged span (snap, minimum, future cut), duplicate span, preset span (D8, D11, D17) |
| `MonthSummary` | per day: logged, target reached, tags (D19) |

## View models and views (`ChronoFeatures/Timeline`)

- `TimelineViewModel`: view, selected day, filter, selected block, zoom; follows entries (the shown days and the week before the selected one), session, tags and targets; creates presets; adjusts and resets overrides; opens editors; deletes. One instance for the app's lifetime.
- Views: `TimelineScreen`, header, hour grid with day columns and blocks, month grid, legend, metrics, breakdown, presets and inspector cards.
- **Changes to `tracker`:** `EntryEditorViewModel` accepts a prefilled new entry (times, title, tags, notes); `TrackerCommands` asks one shared "is an editor open?" check instead of looking only at the tracker's sheet (D21).

No migration, no new store method expected, no new package. Swift Charts (part of macOS) draws the sparkline.

## Testing Strategy (additions)

| Level | Covers |
|---|---|
| Rules | spans and navigation across month and year ends; layout: midnight cut, gaps, lanes for chains and nests, touching entries; summaries incl. same-moment comparison and day off; every placement edge (midnight, now, empty day) |
| View model | on the fakes with a manual clock: navigation, filter, selection after delete, presets, override steps and limits, editor prefill; app commands while the sheet is open |
| Keys | ⌥− / ⌥+ with real events: they act on the screen and stay with a focused text field |
| Contrast | `ChronoDesign`: primary text on a tinted block in both themes, for the lightest and darkest tag colours |
| Rendering | week, day, month, empty, overlap, running; inspector; both themes |
| Performance | a week and a month among 10,000 entries |
| UI flow | one new flow: ⌘2, add a preset, select its block, open and save the editor, switch to Month and back, accessibility audit |

## Implementation notes (2026-12-06)

- **Block style:** `ChronoDesign.BlockSurface`: tag colour at the pill's 20% tint, 8% when dimmed, selected and LIVE with a 2 pt accent border and the same fill. All block text is `textPrimary`. `BlockSurfaceTests` checks it on white, black, yellow, the accent and `textMuted` as tag colours, on the real canvas, in both themes, for every fill used. Secondary and muted text on a tinted block do **not** reach 4.5:1 on all surfaces (secondary 3.4–4.0 on `surfaceContainer`, muted 2.5–3.1), so blocks use neither; the subtitle is primary too.
- **Redraw:** the grid and side cards redraw once a minute (`TimelineView(.everyMinute)`); only the LIVE clock ticks by the second, and only while running. Idle Release build with the timeline open: 0.01 s CPU per 20 s; with a running session 0.25 s.
- **The grid** opens by an explicit scroll position (`ScrollPosition(y:)`); `scrollTo` from `onAppear` didn't move it. The month is a plain `Grid` (a `LazyVGrid` left a row out of the drawing).
- **Changes to `tracker`:** `EntryPrefill` and `EntryEditorViewModel(prefill:)`; `TrackerViewModel.otherEditorIsOpen` and `isEditorOpen` (own sheet or another's); `TrackerScreen` closes its sheet when it disappears (as the timeline does), `TrackerCommands` doesn't navigate when another screen's sheet is open, and `presentNewEntry`/`presentTagPicker` refuse when any sheet is open. `App/TimelineWiring.swift` sets `otherEditorIsOpen`; probed in the running app that ⌘N with the timeline's sheet open stays on the timeline and the tracker gets no editor.
- **Strings** shared with other modules moved to `SharedStrings` ("View", "Quick Presets").
- **Coverage:** `TimelineViewModel.swift` 96.9%, `TimelineEditingViewModel.swift` 92.2%. `TimerControlsViewModel+Questions.swift` (tracker) sits outside the ≥ 90% gate and rule B14, which match only files ending in `ViewModel.swift`.
- **Measured:** a week (98 blocks) arrives and lays out in 7 ms, a month (434 blocks) in 11 ms, among 10,000 entries (budgets 100 and 150 ms).

**Unverified until the screen is unlocked:**

1. ~~`TimelineFlowTests`~~ ran and passes (2026-12-06): the view picker is a segmented control (`Month` is a button), and a day in the month grid is clicked by its `timeline.monthDay` identifier.
2. Drag to create with a real mouse (the span maths and the sheet are tested; the gesture is not).
3. ⌥− / ⌥+ in the running app (tested with real events on a window that is never shown).
4. Double-click on a block opens the editor; the inspector scrolls into view on selecting a block (side column).
5. How the grid looks at 15 and 30 minutes, and with the LIVE block at the current time (drawn only in the gallery, which is scrolled to the morning).

## Success Criteria

1. ⌘2 shows this week with today selected; ‹ › and ⌘[ ⌘] move by the view's unit; Today returns.
2. Entries appear at their times with titles; pauses are gaps; an entry across midnight is drawn in both columns and counted on its start day.
3. Overlapping entries sit side by side, marked, and the inspector names the others.
4. Dragging 14:00–16:30 on an empty past area opens the sheet with those times; saving adds the block; Cancel adds nothing.
5. Clicking a block fills the inspector; Edit changes it (including pauses); Duplicate and Delete (asks) work; the running session shows as LIVE.
6. Clicking a legend tag dims the other blocks and leaves the figures alone.
7. Metrics, breakdown and average follow D15–D16; + and − change the day's target everywhere it is shown (footer, tracker) and Reset restores it.
8. Each preset creates its entry where D17 says.
9. The month grid shows per-day figures and opens a day.
10. A week's data arrives within 100 ms and a month's within 150 ms in a database of 10,000 entries.
11. With the timeline's sheet open, ⌘N, ⌥T and ⌘↩ change nothing; ⌥− and ⌥+ type their characters in a text field.
12. `make check-task` green; `ChronoCore` coverage ≥ 95%, view-model files ≥ 90%; catalog, typed identifiers, previews and rendering in both themes; blocks and controls labelled for VoiceOver; no new boundary or floor finding.

## Open Questions

None that block. D3, D9, D10, D17 and D22 are listed for your review in `tasks/decisions-autonomous.md`.
