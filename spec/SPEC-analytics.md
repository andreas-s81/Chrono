# Spec: analytics — V1

Status: implemented; the UI flow passes, except what XCUITest cannot see: see "Unverified".

Module id: `analytics` (capability map row 11). Depends on: `persistence`, `tags`, `schedule`, `app-shell`; it reuses `ChronoCore/Timeline` helpers (spans, the active-time-per-row rule) and, like `timeline`, reads the running session from the store, not from `tracker`. Inherits `SPEC-foundation.md`; only differences and additions are written here.

Visual source of truth: `spec/stitch_macos_personal_time_tracker/chrono_analytics_insights/`.

## Objective

See how your time adds up over weeks and months: how much, how steady, when, and on what.

**In scope:** the Analytics screen (⌘3): ranges 7D, 30D, 90D and YTD; four figures (total tracked with change, daily average against the goal, peak focus window, consistency); the daily trend against the target; the allocation by tag as a donut; a 12-week heatmap with the current streak; report export (CSV, PDF, copy JSON) and saving each chart as an image.

**Not in scope:** exporting entries or a backup (`data-portability`); editing anything; comparing tags with their weekly targets; custom date ranges; the design's percentile ("Top 2%"), "deep work" classification and "High Density Modality" label (they need data Chrono doesn't have).

## Decisions

**!** marks a departure from the design or an earlier document.

| # | Question | Decision |
|---|---|---|
| D1 | Ranges | **7D, 30D, 90D, YTD**; 30D at first, not remembered. A range is whole calendar days ending today (the Mac's calendar and time zone). YTD runs from 1 January. |
| D2 | Which day does time belong to | The day the entry starts (timeline D1, tags D4), plus the running session. The session makes the figures move: they refresh once a minute while it runs, never by the second. |
| D0 | Days before there was data | Averages, consistency and compliance count only days **from the first day with an entry in the loaded window** on, so a new install or a YTD range doesn't start with months of zeros. The window is the one D15 describes. |
| D3 | Total Tracked | Active time in the range ("128h 40m"). The change is a percentage against the **previous period up to the same moment**, as `timeline` D15 does: the same number of days before the range (YTD: the same dates a year earlier), with the last of them cut at the same time of day. No change is shown when the previous period has nothing ("No earlier data"). |
| D4 | Daily Average | Logged time ÷ the days that have a target and have begun (today included, as `timeline` D15 does, so the two screens agree), counting only time logged on those days; weekend work doesn't raise it. Days before the first entry are left out (D0). The **Goal** is the mean target of those days; the bar fills to average ÷ goal. Without any such day: "—", no goal. |
| D5 **!** | Peak Focus | The design's "42% deep work" needs a classification Chrono doesn't have. Instead: the 2½ hour window of the day (30 minute steps, on the wall clock) in which the most active time was tracked over the range, with the **share of all tracked time that fell inside it** ("42% of tracked time"). Pauses are not active time. Nothing tracked: "—". The window never wraps past midnight (it starts between 00:00 and 21:30); ties go to the earliest window that starts on tracked time (a window never starts on empty steps when sliding it forward keeps the same time). The word "Morning window" becomes Morning (before 12:00), Afternoon (before 17:00) or Evening, by the window's start. |
| D6 **!** | Consistency | The design shows 94/100, "Consistent streak" and "Top 2%". Defined here: the mean over the days that have a target and have begun of min(logged ÷ target, 1), × 100, rounded. **Today counts only once it is over or has already reached its target** (in the morning it would be a certain miss); days before the first entry are left out (D0). The words: 80 and up "Consistent", 50–79 "Building", below 50 "Irregular". "Top 2%" is not built (no population to compare with, map interpretation 10). No such day: "—". |
| D7 | Daily Focus Trend | A bar per day (7, 30, 90 or up to 366). Bars reaching the day's own target are `accentPrimary`; the others are muted; the target is drawn as a step line through each day's own target (flat when the targets are even, as they are with an even distribution), labelled with the goal, "Target (6.5h)". A day off has a low muted bar and no target. Hovering a bar names its date and time; VoiceOver can read every bar (day, time, target). The design's "Tracked continuous focus session blocks against reference baseline" becomes "Tracked time per day against your daily target". |
| D8 **!** | Category Allocation | A category is a **tag**. So the donut's parts add up to 100%, each entry counts for **its first tag in sidebar order** (the rule `timeline` uses for block colour); entries without a tag are "No tag" in a neutral colour. (The sidebar and tags screen count an entry in full for every tag; this card says "by first tag".) At most five rows plus "Other"; each row: colour, name, time, share. The centre shows the total. Tag colours are the tags' own. |
| D9 **!** | "Target compliance" | The design's footer "High Density Modality" is not built. The footer shows "Days on target" and "17 of 22" (built this way, so no plural form is needed): days with a target that have ended (today only if it already reached its target) and how many reached it; days before the first entry are left out (D0). |
| D10 | Heatmap | The last 12 calendar weeks ending with the current one (weeks start as the Mac's calendar says); a column per week, a row per weekday, labels on every other row. Five steps by logged time: none, under 2 h, under 4 h, under 8 h, 8 h or more (named constants), drawn as the accent at rising strength on the canvas. Days after today are empty. Always 12 weeks, whatever the range. Every cell is read by VoiceOver with its date and time, so the colour is never the only signal. |
| D11 | Current streak | Consecutive **working days** (days with a target) back from today with at least half of their target logged. A day off with any time logged adds one to the streak; a day off with none is skipped (half of a zero target would otherwise count). Today doesn't break it while it is not yet over and has less than half. It looks back at most 366 days; at that limit the pill reads "366+ day streak" (built as "16-day streak" / "366+ day streak", which needs no plural form). |
| D12 **!** | Export Report | A menu with **Export as CSV**, **Export as PDF** and **Copy Raw JSON**. The design's ⌘E and ⌥P hints are not built: ⌘E is Backup & Export. The report is the screen's figures, not your entries: those are `data-portability`'s export. **CSV** (RFC 4180): one row per day of the range: date (ISO 8601), tracked seconds, target seconds; a header row (`date,tracked_seconds,target_seconds`); CRLF. No free text, so nothing needs quoting. **JSON** (`"format": "chrono-report"`, `"version": 1`, no URL; the marker keeps it apart from `data-portability`'s export, map interpretation 13): period, summary, days and categories, with durations in seconds. **PDF**: one page showing the screen's cards in the current theme, from a dedicated layout (D13). CSV and PDF go through the system's save panel (the sandbox already allows user-selected files); JSON goes to the pasteboard. |
| D13 | Chart images and rendering | Each chart card has a "Save as Image" button: the card as a PNG at 2× in the current theme, through the save panel. The PNGs and the PDF come from a dedicated non-scrolling layout of the cards alone (no buttons or menu), with the theme, locale and calendar applied explicitly: `ImageRenderer` neither draws scroll views nor inherits the screen's environment. |
| D14 | Empty range | Figures show zero or "—"; the cards say "Nothing tracked in this range" with the heatmap grid still drawn; the trend card says it too. Export still works: the CSV has its zero rows and the JSON zero totals (no extra message). A source that fails shows its message above the cards (and the figures stay out until a later start succeeds). |
| D15 | Window and data | The **entries** loaded cover the range or the 366 days the streak looks back, whichever starts earlier, plus the targets for that span. The previous period's whole days come from `EntryStore.observeTotals(startingIn:)` (no new store method), and only the entries of its last day are loaded, for the same-moment cut (D3). The range, the window and "after today" follow the day: a day change restarts the subscriptions (`DayChangeSource`, as `tracker` does). The store subscriptions start from the screen's `.task` and stop when it goes away (a hidden screen doesn't re-fetch hundreds of days on every commit). The session comes from the active-session store. |
| D17 **!** | Past targets | Chrono keeps no history of schedule changes: the target of a past day is computed from **today's** schedule, holidays, stored overrides and day-off markers. Changing the workweek therefore changes the goal, consistency, compliance, streak and bar colours of past days. Accepted for V1. |
| D16 | Not built | Design's "METRICS /" crumb text beyond the screen title, the user's rank, and any hover tooltip beyond D7. |
| D18 | Days off | A day marked as vacation, sick or time off in lieu (schedule D27) counts as a day off for the streak, consistency, compliance, daily average and trend (a muted bar and no goal step), **including a time off in lieu whose target is kept**: analytics reads `DailyTargetService.statuses(in:)` and zeroes the target of every marked day in `AnalyticsInput`. The overtime balance (schedule D25) is not computed here and still counts a TOIL day's full target. Time logged on a marked day behaves as on any day off (D11). |

Named constants (NFR MN2) live in `AnalyticsLimits`: ranges, window length 150 min and step 30 min, 12 weeks, heatmap steps, streak share 0.5 and lookback 366, donut rows 5, consistency words' bounds.

## Domain (`ChronoCore/Analytics`, pure and `Sendable`)

| Type | Answers |
|---|---|
| `AnalyticsRange`, `AnalyticsPeriod` | the days of a range, the previous period, the data window (D1, D3, D15) |
| `AnalyticsReport` (`Aggregates` from finished entries, then `report(session:at:)`) | total, change, per day, average and goal, peak window, consistency, categories, heatmap cells, streak, target compliance (D3–D11) |
| `ReportEncoding` | the CSV and JSON of a report (D12) |

## View model and views (`ChronoFeatures/Analytics`)

- `AnalyticsViewModel`: range; follows entries, previous-period totals, session, tags and targets; keeps `AnalyticsReport.Aggregates`, built from **finished entries** only when the store emits (never on a clock): logged time per day, active time per 30 minute step of the day, per-category totals, the previous period's whole-day total and the entries of its last day. Every **figure** is computed in a read pass from those aggregates, the session and `now` (`aggregates.report(session:at:)`), inside the view's `TimelineView(.everyMinute)`: the same-moment cut, whether today counts (D6, D9), the peak window, shares, streak and consistency all depend on `now`, so none is stored. The CSV, JSON and PDF call the same read pass at `time.now`, so a file always matches the screen. A day change restarts the follow. No timer of its own (AR7); hover; failure message.
- Views: `AnalyticsScreen`, header with range picker and export menu, four figure cards, trend chart (Swift Charts), donut (Swift Charts `SectorMark`), heatmap, chart image and PDF rendering (`ImageRenderer`), save panels through `.fileExporter`.
- **Wiring (`App/`):** one view model for the app's lifetime, like the timeline's; the pasteboard write is a closure from `App/`.
- **Changes to other modules:** `ChronoDesign` gets the heatmap's step opacities (tokens); none to `tracker`, `tags` or `schedule`.

No migration, no new store method expected, no new package, no entitlement change.

## Testing Strategy (additions)

| Level | Covers |
|---|---|
| Rules | reading the aggregates with a session equals a from-scratch report that treats the session as an entry ending at that moment, at several moments (morning, just after the target is reached, just after midnight); days before the first entry left out; today counted only once over or on target; periods across month, year and leap-day ends; YTD on 1 January; previous period and the same-moment cut; average and goal with days off, holidays (target 0) and the day in progress; peak window across midnight, pauses, ties, an empty range; consistency bounds; first-tag donut shares summing to 100 with rounding; heatmap weeks for Monday-first and Sunday-first calendars; streak with days off, today empty, the lookback limit |
| Encoding | CSV header, CRLF, zero rows; JSON field names and version |
| View model | on the fakes with a manual clock: range changes, session read at a later moment, follow, day change restarting it, hover, failure; exports equal the figures at the same moment |
| Contrast and tokens | `ChronoDesign`: every heatmap step differs from its neighbour and from the canvas by a contrast ratio of at least 1.3:1 in both themes (they are shapes read by VoiceOver labels, not text, so 3:1 is not required) |
| Rendering | all cards, empty and full, each range, both themes; PDF and PNG output are non-empty and the right size |
| Performance | a range and its load among 10,000 entries over two years: 90D within 150 ms, YTD within 250 ms |
| UI flow | **extends** the navigation flow: ⌘3, change the range, open the export menu, accessibility audit |

## Success Criteria

1. ⌘3 shows 30D; 7D, 90D and YTD change every card; the previous period follows D3.
2. Total, change, average and goal, peak window and consistency follow D3–D6, including empty and day-off cases, and marked days of every kind (a week with a TOIL day keeps the streak, consistency and daily average, and its bar is muted).
3. The trend shows a bar per day with the target line; hovering names a day; VoiceOver reads the trend as one image (title and "Days on target: n of m") and the heatmap cells one by one (D7).
4. The donut's parts add up to 100% with no tag counted twice; the rows and the centre agree with Total Tracked.
5. The heatmap shows 12 weeks with the streak of D11.
6. CSV and PDF are saved where chosen; JSON is on the pasteboard; each chart saves as an image; their figures equal the screen's.
7. A running session moves the figures at most once a minute, and the aggregates of finished entries aren't rebuilt for it. A file exported at a moment shows the same figures as the screen at that moment.
8. The data for 90D arrives within 150 ms and for YTD within 250 ms in a database of 10,000 entries over two years.
9. `make check-task` green; `ChronoCore` coverage ≥ 95%, view-model files ≥ 90%; catalog, typed identifiers, previews and rendering in both themes; charts and cells labelled for VoiceOver; no new boundary or floor finding.

## Implementation notes

- **Data:** `AnalyticsAggregates` is built from finished entries on store emissions, and the report is a read pass at `now`; a property test proves that reading the aggregates with a running or paused session equals a from-scratch report that treats the session as an entry ending then (morning, just after the target, just after midnight). The view model waits for all five sources (entries, previous total, previous last day, targets, tags) before showing a period, so a range change never mixes periods.
- **Two traps:** YTD on 1 January has no whole earlier day, and a `nil` interval means all time to the store, so it is never passed; the previous period's last day is fetched by overlap, which returns entries that began the evening before, so they are filtered to those that start in the day (already counted in the whole-day total).
- **Peak window ties** go to the earliest window that starts on tracked time (D5 reworded).
- **Files:** `ReportLayout` (PDF, 1000 pt wide, one page) and `ChartImage` (760 pt, PNG at 2×) draw the cards with theme, locale and calendar applied explicitly; checked by rendering them to files and looking at them. `AnalyticsExporter` holds the file for `.fileExporter`; JSON goes through a closure from `App/AnalyticsWiring.swift`.
- **Trend:** Swift Charts bars with one rule per working day for the target; the chart is **one accessibility element** (an image with the days-on-target value), since the bars' own per-day elements had no role and failed the accessibility audit; hover via `onContinuousHover` on the chart overlay.
- **Coverage:** `AnalyticsViewModel.swift` 96.6%; `ChronoCore` 97.5%.
- **Measured:** the data for 90D arrives and is reduced in 45 ms, YTD in 52 ms, among 10,000 entries over two years (budgets 150 and 250 ms). Release build with the screen open (in memory, measured with the Mac locked, so the window counts as unseen, as for the timeline): idle 0.01 s CPU per 20 s, with a running session 0.32 s (the status item's clock and the tracker account for most of it). Probed in the running app (in-memory): opening the screen subscribes and loads, a range change reloads for 90 days.

**Unverified** (check by hand): open ⌘3, choose each range and look at the figures with your own data (consistency and peak focus, D5, D6).

1. XCUITest **cannot see the items of the Export pop-up menu**, so the flow only checks the button and Esc; try the three exports by hand (Copy Raw JSON, then paste it somewhere) and Save as Image on each chart.
2. The save panel from `.fileExporter` (CSV, PDF, PNG): its default file name and that the file arrives where chosen; only the bytes are tested.
3. Hovering a trend bar names its day (the hover area is unit-tested only through the binding, not by moving a pointer).
4. VoiceOver over the trend chart (one element, per-day bar navigation was dropped) and the heatmap cells: labelled, not listened to.
5. How the cards look at other window widths: drawn at 1056 and 700 points wide.

## Open Questions

None.
