# Spec: schedule — V1

Status: implemented; the UI flows pass. Holidays come from a public API, not the Mac's calendars; there are no overtime alerts.
Module id: `schedule` (see `spec/capability-map.md`). Depends on: `persistence`, `app-shell` (and `timer-core`'s `TimerService` for the idle actions and the lunch rule's input).
Inherits tech stack, commands, layout, code style, testing, boundaries and Non-Functional Requirements from `spec/SPEC-foundation.md`. Only differences and additions are listed here. **This module adds Chrono's only network access** (D15, D16), an exception recorded in `SPEC-foundation.md` and the capability map.

Visual source of truth: `spec/stitch_macos_personal_time_tracker/chrono_schedule_workweek_settings/` (`screen.png` and `code.html`), and the sidebar footer card in `chrono_active_tracker_today/screen.png`.

## Objective

Tell Chrono how much you mean to work, and look after you while you do. The user sets the workweek (active days and hours), the weekly target, the core work window, the lunch rule, the idle threshold, a micro-break rhythm and a holiday region. From these, `schedule` answers one question for the whole app, **"what is the target for this day?"**, and it runs the automations: break reminders and the idle prompt.

Users: you on the Settings screen (⌘,); `tracker` (daily target ring, lunch deduction on commit), `menu-bar` (today's work), `timeline` (weekly metrics, daily breakdown and its "⌥± adjust"), `analytics` (daily average vs goal, trend vs target), and the sidebar footer.

Done looks like this:
- every setting on the Settings screen applies at once; the workweek and the lunch rule are edited in a dialog and stored with Apply; Reset Defaults asks, then restores the defaults;
- `DailyTargetService` gives the target for any day, including public holidays and per-day overrides, and the weekly target for any week;
- public holidays for the chosen country and region are fetched from a public API, stored locally and work offline from then on;
- the sidebar footer shows "Work Target 6h 40m / 8h" for today and follows a running timer;
- while a timer runs: a break reminder after each stretch of continuous work, and, after the Mac was idle longer than the threshold, a prompt to keep, remove or split off that time;
- at commit, `tracker` can ask `schedule` whether a lunch deduction applies;
- days you did not work (vacation, sick days, time off in lieu) are marked, and each changes the target, the footer and the overtime balance the way it should (D26–D31).

**In scope:** the schedule settings model, rules and defaults; `DailyTargetService`; target overrides (storage and rules; the UI is `timeline`'s); the holiday API client, its local cache and refresh; idle detection; break-reminder planning and delivery; the idle prompt; the lunch rule; the day-off markers (storage and rules; entering and listing them is `timeline`'s); the screen; the footer slot; the network entitlement and its `CONSTRAINTS.md` exception.

**Not in scope** (owned elsewhere): the commit sheet that shows a lunch deduction (`tracker`, `menu-bar`); the daily-breakdown adjust UI, the Day Off menu, the day-off sheet and the Days Off card (`timeline`); charts against the target and the overtime by month (`analytics`); pausing the timer for a break (deferred).

## Decisions taken in this spec

You decided D1 (everything applies at once; the workweek and the lunch rule in dialogs), D3, D7, D12 (no overtime alerts), D15 (public API at `nagerholidays.com`, cached; not the Mac's calendars) and D34 (choosing Auto-deduct is the confirmation); the others were proposed and approved as written.

| # | Question | Decision |
|---|---|---|
| D1 | Saving | **Everything applies at once** (the macOS standard); there is no Save button and no draft on the screen. Each change is one write of the whole `ScheduleSettings` under one key: the stored value with that change. The master switch (D6), idle threshold, rhythm, holiday country, region and "Adjust weekly quota" apply on change; the default title (D24) and the overtime seed (D25) on Return or when the field loses focus, not per keystroke. **Two dialogs** edit settings whose fields depend on each other: *Workweek Schedule* (D32) and *Lunch Deduction* (D33). Each is a sheet that starts from the stored value, edits its own copy and stores it with **Apply** in one write; **Cancel**, ✕ and Esc drop it, Return is Apply, and Apply is disabled while the copy is invalid, with the reason in the footer. Every write starts from the latest stored value and changes only its own fields, so a dialog's Apply keeps a setting changed elsewhere while it was open. A failed write says why: an instant control shows an alert and returns to the stored value; a dialog stays open with its copy and says it in its footer. While a dialog is open the window is held (app-shell "Window holds"), so nothing can navigate away and drop it. **Reset Defaults** asks first ("Reset all settings on this screen to their defaults? Your existing overtime stays."), then writes `ScheduleDefaults.settings` in one write, keeping the stored `overtimeSeed`: the seed is data typed from another system, not a preference. A stored value that fails to decode or validate is replaced by the first change, Apply or reset. |
| D2 | Active days | A set of weekdays. At least one must be active. Shown in the order of `calendar.firstWeekday` (NFR MN6), so Monday first in `en_GB`/`de_DE` and Sunday first in `en_US`. |
| D3 | Weekly target and daily hours | **The weekly target is always set directly; days must sum to it.** **Even:** each active day gets weekly target ÷ active days. The split is computed, never stored (NFR AR4), in whole seconds; leftover seconds go one each to the earliest active days, so the days always sum exactly. **Flexible:** each active day has its own hours; Apply is refused until they add up to the weekly target, and the Workweek dialog's footer shows the difference (D32) ("38.0 of 40.0 h · 2.0 h left"). Presets (35, 37.5, 40, 45 h) set the weekly target only. Switching Even → Flexible seeds the days with the even split; Flexible → Even drops the per-day values. |
| D4 | Ranges | Weekly target 0.5–112 h, daily hours 0.5–16 h, both in 0.5 h steps (stepper ±0.5 h). In Even mode a split above 16 h is refused (e.g. 45 h on 2 days). Named in `ScheduleLimits` (NFR MN2). |
| D5 | Core work window | A start and end time of day, 15 min steps, start < end, same day. Edited with two time pickers in the Workweek Schedule dialog (D32), with the 24 h bar under them as a display. It is stored and offered to other modules (`timeline` may shade it; `automation` times its nudges and the overnight Stop by it); nothing enforces it. |
| D6 | "Automatic Breaks & Ergonomics" switch | One master switch for the card: lunch deduction, idle prompt and break reminders. Off keeps their values but disables all three. Lunch also has its own switch (D9); `Automation.lunchApplies` is true only when both are on, and every reader of "the lunch rule is on" asks it. |
| D7 | Micro-break rhythm | **Break reminders.** Presets only: Standard 50/10, Pomodoro 25/5, Deep Sprint 90/20, and **None** (`BreakRhythm.off`, tile value "No reminders"), which turns break reminders off on their own while lunch and idle keep working. Stored as `"off"`. While a session runs, after *work* minutes of continuous active time (since the session started or was last resumed) a notification says "50 min of work — time for a 10 min break". If the session keeps running, it repeats every *work* minutes. Pausing and resuming restarts the count. Chrono never pauses by itself (map interpretation 4, timer-core boundary). |
| D8 | Daily Rest (capacity summary) | ⌊day's target ÷ (work + rest)⌋ × rest, on the average active day: 8 h with Standard → 8 × 10 min = 1h 20m, as in the design. With the rhythm None it is 0. |
| D9 | Lunch deduction | Confirms map interpretation 14. Defaults: on, deduct 45 min after 5 h, Ask first. `LunchRule.proposedDeduction(for:at:)` returns the deduction when the rule is on (`LunchRule.isEnabled`, default `true`, stored only when `false`, so older settings read on), the session's active time is at least the threshold **and** no single pause in it is at least the deduction length; otherwise `nil`. What happens then is D34's `lunchDecision`. Deduction 15–90 min (5 min steps), threshold 3–8 h (0.5 h steps); the dialog (D33) offers the presets `ScheduleLimits.lunchThresholdPresets` (4, 5, 6 h) and `lunchDeductionPresets` (30, 45, 60 min), and a stored value outside them (5.5 h, 50 min) shows as one more selected chip, so the ranges and validation are unchanged. Disabled by D6's switch or its own. **Lunch start** (`LunchRule.start`, default 12:00, 15 min steps, inside the core window, and the whole pause must fit inside it): where `timeline`'s Log Default Workday puts the lunch pause, and where a deduction goes: `LunchRule.pause(lasting:in:at:calendar:)` places it from the lunch start on the session's first day, moved just enough to lie inside the session's span, and committing it merges the pauses it overlaps into it, so paused time is not taken off twice. A deduction is a `manual` pause in the entry, visible and editable like any other; picked in the same dialog, stored only when not the default (older settings read 12:00) and validated only while the rule is on (`lunchApplies`, `.lunchStartOutOfRange`). The deduction proposal itself ignores it. |
| D10 | Idle detection | Confirms map interpretation 4. Threshold options 2, 5, 10, 15, 30 min (default 5). Only while a session **runs** and D6 is on: `IdleMonitor` reads the HID idle time (`CGEventSource.secondsSinceLastEventType`) every 30 s, and every 2 s once the Mac has been idle past the threshold, so it notices the return quickly. System sleep counts as idle: on wake, a sleep that began while the session ran and lasted past the threshold is handled the same way, idle start = the earlier of last input and sleep start. Nothing runs while no session runs (NFR QA2). |
| D11 | Idle prompt | On return, one prompt: "You were away 32 min (11:00–11:32)." with **Keep**, **Remove Idle Time** (`TimerService.removeIdle(from:until:)`) and **Split Here** (`splitAtIdle(from:resumingAt:)`): only the time away is affected, however late the answer comes (`SPEC-timer-core.md` "Answering late"). It is shown as a notification with these actions, and as an alert in the main window when Chrono is frontmost; the first answer wins and closes the other. Dismissing the notification counts as Keep. When the time away began after the core window's end plus 30 min, or crosses midnight, a fourth answer comes first: **Stop When I Left** on the notification, **Stop at 18:30** in the alert, which logs the session ending at the idle start through `automation` (`SPEC-automation.md` D6). If the session was paused, stopped or replaced before the answer, the prompt is dropped without changing anything. A second idle period before an answer replaces the first prompt with one covering both (idle start = the first one's). |
| D12 | Overtime alerts | **Not built** (D25's balance is a figure, not an alert). The capability map's "overtime alerts" are removed from V1; the footer and `tracker`'s ring already show progress past the target. |
| D13 | Notification timing | Break reminders are **scheduled ahead** as `UNNotificationRequest`s with time-interval triggers, computed by a pure planner from the session and the settings; nothing polls for them. They are re-planned on every session change and settings change, and all cancelled when no session runs. They are planned up to `ReminderPlan.horizon` (12 h) ahead. |
| D14 | Notification permission | Asked after the first change you make on this screen (an instant change or a dialog's Apply) that leaves automation on; macOS's prompt explains itself. If denied, the card shows "Notifications are off for Chrono" with a button that opens System Settings › Notifications; idle prompts still appear as an in-app alert when Chrono is frontmost. The permission is the app's one `NotificationAccess` (in `ChronoCore/Schedule`), shared with `automation`'s Nudges card: it is read again whenever Chrono becomes active, and when it turns to allowed, wherever that happened (this card, the Nudges card, System Settings), the reminders and the nudges are planned again. |
| D15 | Holidays | **From the public Nager.Date API, cached locally**, not from the Mac's calendars. Two endpoints on `https://nagerholidays.com/api`, HTTPS only: `GET /api/v3/AvailableCountries` (`countryCode`, `name`) and `GET /api/v3/PublicHolidays/{year}/{countryCode}` (`date`, `localName`, `name`, `global`, `counties`, `types`). Both answer HTTP 200 with no redirect and no API key; the docs state "No Rate Limits". The docs page documents a newer `GET /api/v4/Holidays/{countryCode}/{year}` (`nationalHoliday`, `subdivisionCodes`, `holidayTypes`, English `name` only) but no v4 country list, so V1 uses v3 for both; moving the holiday call to v4 later changes only the client and its fixtures. The user picks a **country**, then optionally a **region** (ISO 3166-2 code such as `DE-BY`, taken from the `counties` found in that country's data; "Whole country" = national holidays only). A holiday applies when `types` contains `Public` and it is `global` or its `counties` contain the region. With "Adjust weekly quota for holidays" on, a holiday on an active day has target 0 and that week's target drops by that day's hours. No country chosen = no holidays. The design's flag and "Calendar Subscription URL" are not built (map interpretation 10). |
| D16 | Network | **The only network access in Chrono** (an exception to foundation's Never). One client, `NagerHolidayClient` in `ChronoSystem`, the only file allowed to use `URLSession` (`CONSTRAINTS.md` rule B8 names it). It sends nothing but the year and country code in the path: an ephemeral `URLSessionConfiguration` (no cookies, cache or credentials), a generic `User-Agent: Chrono`, a 15 s timeout, and a response size cap of 1 MB. Responses are decoded strictly and validated (dates parse, codes match `[A-Z]{2}` / `[A-Z]{2}-[A-Z0-9]{1,3}`, names ≤ 200 characters); anything else is rejected and the cache is kept. Adds the **`com.apple.security.network.client`** entitlement; the calendars entitlement is **not** added. |
| D17 | When Chrono fetches | Only: (a) when the user opens the country picker and the country list isn't cached; (b) when the user picks a country in the picker: the choice is stored at once (D1) and its current and next year are downloaded unless cached, so the region list appears as soon as the data is there (regions come from the country's data, D15); (c) when the user presses Refresh; (d) once a day at most, at launch or on a day change, if the cache lacks the current or next year for the saved country (so the new year's holidays arrive in December). A failed fetch keeps the cache and shows "Couldn't update holidays · Last updated 5 Dec 2026 · Retry". Nothing is fetched while no country is chosen. |
| D18 | Holiday cache | Stored in Chrono's database (`holidayCountry`, `publicHoliday`, migration `"v4"`) per country and year, **unfiltered**, so changing the region works offline. A fetch replaces that country-year's rows in one transaction. Holidays are reference data, not user data: they may be logged and are excluded from exports. |
| D19 | Region names | The API gives region codes only. The picker shows `Bavaria (DE-BY)` where a name is known from a bundled table for Germany's 16 states (String Catalog), and the bare code elsewhere. More name tables can be added later without a schema change. |
| D20 | Target overrides | Map interpretation 16. A per-day target set from `timeline`'s daily breakdown wins over the holiday rule and the weekday for that day; a vacation or sick marker (D27) wins over it. Stored in a `targetOverride` table keyed by local day (`yyyy-MM-dd`), 0–16 h. Removing it restores the computed target. `schedule` owns the table, store and rules; `timeline` owns the UI. |
| D21 | Which time counts as "logged today" | Same rule as `tags` D4: an entry counts toward the day **in which it starts**, plus the running session's active time for today. One pure rule, `LoggedTime`, used by the footer and (later) `tracker`. |
| D22 | Footer card | "Work Target" over `6h 40m / 8h` (`DurationFormat.compact`), and a dot in the accent colour while a session runs, muted otherwise. On a day with target 0 it reads `6h 40m / day off`; on a marked day it names the kind (`0h / Vacation`, `0h / 8h · TOIL`, D30). It redraws once a minute through `TimelineView(.everyMinute)` only while a session runs (NFR AR7); otherwise on changes. Not a button in V1. |
| D23 | Migration order | `tags` lands first (`"v3"`, `SPEC-tags.md` D16); `schedule` takes `"v4"`. |
| D24 | Default title | A new entry or session with a blank title (empty or only spaces) gets the **default title**: the text set in the *New Entries* card on this screen, or "Work" (String Catalog) while that is empty. It applies where something new is born without a title: the timer started from the work-item field, the menu bar, the palette or a tag's Start, *Add Entry* (tracker sheet, timeline sheet and drag-to-create, which all use the tracker's editor), the timeline's *Log Default Workday*, and a start from outside Chrono: a Shortcut, a `chrono://start` link or the morning nudge's Start (automation D3, D8, D10), all through `AutomationCommands`. `DefaultTitle` (`ChronoCore`) resolves it; the app hands it the catalog's "Work". It does **not** apply to editing an entry (blanking a title stays blank), to resuming an entry, or to the session Chrono starts itself after an idle prompt. Part of `ScheduleSettings` (stored at once, D1): `defaultTitle: String`, at most 500 characters, stored only when not blank, so older settings read as blank. |
| D25 | Overtime balance | D12's "no overtime alerts" stands: this is a figure, not an alert. **Balance = seed + Σ(logged − target)** over every day from the day of the first entry **through yesterday** (today is still in progress, so it never swings the figure). *Logged* follows D21 (an entry counts on the day it starts, by active time); *target* is `DailyTargetService`'s for that day (overrides and holidays included). A day with a target and no entries counts as fully missed; time on a day with no target is all extra. The *seed* is overtime from before Chrono, in `ScheduleSettings.overtimeSeed` (±1,000 h, whole seconds, stored only when not zero, so older settings read as zero), typed on the Schedule screen's *Overtime* card as `37:20`, `-5:30` or decimal hours (`37.5`); it is stored on Return or when the field loses focus (D1); text that isn't a time shows a hint, stores nothing, and gives way to the stored value when the field loses focus. The card shows the total; the sidebar footer shows "Overtime +2h 5m" under Work Target when the total isn't zero. `OvertimeRules.months` splits the same sum into calendar months for `analytics` (its D19); the seed belongs to no month. **Known limitation:** targets are computed from the *current* settings, so changing the weekly target or active days rewrites the past balance; Chrono keeps no history of old schedules. |
| D26 | Days off: why and how | Public holidays are automatic (D15); this adds the days only you know about. Other trackers split days that **reduce what you are expected to work** (vacation, sick, holidays: target 0) from days **paid out of your balance** (time off in lieu). Setting the target to 0 is wrong for the second, so the model is the target per kind, and the balance (D25) needs no new maths. A marked day is not read as a missed day by the screens and analytics. |
| D27 | Kinds and target | `DayOffKind`: `.vacation`, `.sick`, `.timeOffInLieu` (labels "Vacation", "Sick day", "Time off in lieu"; chips and the footer say "TOIL"; symbols `sun.max`, `cross.case`, `clock.arrow.circlepath`; no new colour tokens). One marker per day, whole days only. `DailyTarget.target(on:)`: **vacation or sick → 0**, whatever the override or the adjust-quota switch says (the marker is an explicit choice); **time off in lieu → the target the day would have without the marker** (override, else holiday rule, else weekday); otherwise D20. The weekly target is the sum, so vacation and sick weeks shrink and TOIL weeks do not. Balance: a 40 h week with one TOIL day and 32 h logged leaves the balance as it was (the day's 8 h target is covered by the 8 h of overtime taken); marking it vacation instead leaves it as it was too, but the week's target reads 32 h. Time logged on a day off is allowed and counts as extra. |
| D28 | What can be marked | A day whose target **without the marker** is above 0 (`DayOffRules.canMark`). A weekend day, a day outside the active days and a public holiday with adjust on can't be marked (nothing to take off); a range skips them and says so (`skipReason`). Marks already stored stay stored if the schedule later makes the target 0; they then change nothing and show muted. |
| D29 | Store and service | `DayOffStore` (`daysOff(in:)`, `setDaysOff(_:for:)` with nil removing and one transaction per call, `observeDaysOff(in:)`), GRDB and in-memory with contract tests, in `Stores` as `daysOff`; table `dayOff`, migration `"v5"`. `DailyTargetService` stays the one way to ask for a target and gains `status(on:)`, `statuses(in:)` and `observeStatuses(in:)` returning `DayStatus` (`target`, `kind`, `isPublicHoliday`, `holidayName`, `isOff`; `holidayName` is the region's holiday by its English name, two on one day joined with " · "), so no module re-derives "day off" from a target of 0; `observeTargets` also fires on marker changes. It also gives `planDaysOff(in:)` (what a range marks and skips, and which of those days have entries) for the sheet and the timeline. |
| D30 | Entering and showing | Days off are entered on the **timeline**, not on this screen: they are things that happen, like entries, not settings (`SPEC-timeline.md` D23–D25). The rules behind its sheet and card are here: consecutive days of one kind merge into one row ("Mon 3 Aug – Fri 14 Aug · Vacation · 10 days") and are counted per year by kind ("Vacation 14 · Sick 2 · TOIL 1", `DayOffRules.rows`, `counts`). The sheet takes kind, from and to and says live "10 days will be marked · skips 4 (weekends) and Mon 3 Oct (public holiday)"; when some of the days have entries it adds "3 of these days already have entries" (a warning, saving is still allowed). Saving writes at once: markers are data, not settings (D1); days already marked take the new kind. The footer and the menu bar's Today's Work show the kind where D22 shows "day off". The timeline's target ± buttons are disabled on vacation and sick days (the marker wins) and stay on TOIL days, where they change the deduction. |
| D31 | Consumers | `analytics` and `timeline`'s weekly average treat marked days of **any** kind as days off (the streak, consistency, compliance, daily average and trend skip them; their bars are muted), including a TOIL day whose target is kept; the balance still counts its full target. Snapshots copy the whole database, so markers are in backups; the restore check reads every `dayOff` row back. Exports carry them (`SPEC-data-portability.md`). |
| D32 | Workweek Schedule dialog | The *Workweek & Capacity* card is a summary: a "Workweek Schedule" row with one line, "Mon–Fri · 40.0h/week (8.0h/day even) · Core 09:00–17:30" ("(flexible)" in Flexible; days that aren't a run are listed, "Mon, Wed, Fri"), and **Configure**; under it a read-only strip of the seven day chips in `firstWeekday` order (D2), active ones highlighted, and "5 active days". Configure opens the dialog (D1) with the controls of D2–D5: Active Working Days (seven chips with hours or OFF; click toggles; in Flexible an active chip opens a popover with an hours stepper and "Day off"), Weekly Target Hours (value, ±0.5 h stepper, Quick Presets), Daily Distribution "Even (8.0h/day) \| Flexible", Core Work Window (D5). Its footer previews the change, "5 days · 7.5h/day avg", or says why Apply is disabled: Flexible's "39.0 of 40.0 h · 1.0 h left", an even split above 16 h (D4), or "Lunch at 12:00 falls outside this core window. Move it under Breaks › Lunch Deduction first." (D9). Apply writes only these fields. The model behind it is `WorkweekEditor`, made from the stored value each time the dialog opens. Why a dialog: Flexible must add up to the weekly target, so the fields pass through invalid states; a stepper sends many changes; and each stored change rewrites every target, the reminder plan and the balance (D25's known limitation), so it is one deliberate Apply. |
| D33 | Lunch Deduction dialog | The Breaks card's lunch row ("Deduct 45m after 5.0 continuous hours", "· automatic" added under Auto-deduct, or "Off") opens the dialog (D1): title "Lunch Deduction", subtitle "Suggest a midday break after continuous work."; rows **Enable Lunch Deduction** (`isEnabled`), **After Continuous Work** (threshold chips), **Break Duration** (deduction chips), **When Triggered** ("Ask first \| Auto-deduct", D34), **Lunch Starts** (time picker); with the switch off the other rows are disabled and keep their values. An info line states the rule with the chosen length: "Skipped when the session already has a pause of 45m or longer." (Ask first) or "Deducted when you log a session, unless it already has a pause of 45m or longer." (Auto-deduct). Apply writes only `automation.lunch`; it is refused while the lunch start breaks D9. Model: `LunchEditor`, made from the stored value each time. |
| D34 | Auto-deduct | `LunchRule.mode: LunchMode` (`.ask`, `.automatic`), default `.ask`, stored only when `.automatic`, so older settings read `.ask`. **Choosing Auto-deduct is the confirmation** map interpretation 14 asks for: you set it yourself in D33's dialog, once, instead of at every commit; nothing else turns it on. One decision serves every commit path: `Automation.lunchDecision(for:at:calendar:) -> LunchDecision` (`.none`, `.ask(Pause)`, `.deduct(Pause)`, the pause placed as D9 says) from `lunchApplies` (D6), `proposedDeduction` (D9) and `mode`. On `.deduct` the caller commits with `TimerService.commit(endingAt:lunch:)` and asks nothing: `tracker` D8 (also in the menu-bar panel, menu-bar D6) and `automation` D6, D7 and D11. On `.ask` they ask as before. The too-short rule still comes first. An automatic deduction is logged at `.notice` (session start, active time, deduction); the entry shows the lunch pause like a confirmed one and can be edited afterwards. No toast. |

## Domain Model (`ChronoCore/Schedule`, pure and `Sendable`)

```swift
/// Everything on the Settings screen. Stored as JSON under `SettingKey.schedule`
/// ("schedule.settings"), one value, so a save is atomic (D1).
public struct ScheduleSettings: Codable, Sendable, Equatable {
    public var activeDays: Set<Weekday>                 // D2, never empty
    public var weeklyTarget: Duration                   // D3, D4
    public var distribution: Distribution               // D3
    public var coreWindow: CoreWindow                   // D5
    public var automation: Automation                   // D6–D10
    public var holidays: HolidaySettings                // D15
    public var defaultTitle: String                     // D24, blank = "Work"
    public var overtimeSeed: Duration                   // D25, ±1,000 h, default zero
}

public enum Distribution: Codable, Sendable, Equatable {
    case even
    case flexible([Weekday: Duration])                  // one value per active day, summing to weeklyTarget
}

public struct Automation: Codable, Sendable, Equatable {
    public var isEnabled: Bool                          // D6 master switch
    public var lunch: LunchRule                         // D9, D33, D34
    public var idleThreshold: IdleThreshold             // D10: .two, .five, .ten, .fifteen, .thirty
    public var rhythm: BreakRhythm                      // D7: .standard, .pomodoro, .deepSprint
}

public struct LunchRule: Codable, Sendable, Equatable {
    public var isEnabled: Bool                          // D9, default true
    public var threshold: Duration                      // D9
    public var deduction: Duration                      // D9
    public var start: TimeOfDay                         // D9, default 12:00
    public var mode: LunchMode                          // D34, default .ask
}

public enum LunchMode: String, Codable, Sendable { case ask, automatic }
public enum LunchDecision: Equatable, Sendable { case none, ask(Pause), deduct(Pause) }   // D34

public struct HolidaySettings: Codable, Sendable, Equatable {
    public var region: HolidayRegion?                   // nil = no holidays
    public var adjustsQuota: Bool
}

/// A country (ISO 3166-1 alpha-2) and optionally one of its subdivisions (ISO 3166-2), D15.
public struct HolidayRegion: Codable, Sendable, Hashable {
    public var countryCode: String                      // "DE"
    public var subdivisionCode: String?                 // "DE-BY"; nil = whole country
}

/// One public holiday as cached (D18), before filtering by region.
public struct PublicHoliday: Codable, Sendable, Equatable {
    public var day: DayKey
    public var localName: String
    public var name: String
    public var subdivisionCodes: [String]?              // nil = nationwide (`global`)
}

/// 1 = Sunday … 7 = Saturday, as `Calendar.component(.weekday, …)` returns.
public enum Weekday: Int, Codable, Sendable, CaseIterable { case sunday = 1, monday, tuesday, wednesday, thursday, friday, saturday }

/// A time of day in minutes since midnight, in 15 min steps (D5).
public struct TimeOfDay: Codable, Sendable, Comparable { public var minutes: Int }
public struct CoreWindow: Codable, Sendable, Equatable { public var start: TimeOfDay; public var end: TimeOfDay }

/// A local calendar day, independent of time zone: the key for overrides and holidays.
public struct DayKey: Hashable, Codable, Sendable, Comparable { public var year, month, day: Int }

/// A day you did not work (D27); raw values are what the `dayOff` table stores.
public enum DayOffKind: String, Codable, Sendable, CaseIterable { case vacation, sick, timeOffInLieu }
```

`ScheduleDefaults.settings`: Monday–Friday, 40 h, Even, core 09:00–17:30, automation on, lunch on, 45 min after 5 h, Ask first, starting 12:00, idle 5 min, Standard rhythm, no holiday region, adjust off.

`ScheduleSettings.validated() throws(ScheduleValidationError)`: `.noActiveDays`, `.weeklyTargetOutOfRange`, `.dailyTargetOutOfRange(Weekday)`, `.flexibleSumMismatch(difference: Duration)`, `.flexibleDayNotActive(Weekday)`, `.invalidCoreWindow`, `.lunchOutOfRange`, `.invalidRegion` (codes not matching D16's patterns, or a subdivision of another country). A stored value that fails to decode or validate is treated like an unreadable theme (app-shell): defaults are used, an error is logged and shown on the screen, and the stored value is left alone until the user saves.

### Rules

| Type | Function | Rule |
|---|---|---|
| `WorkweekRules` | `dailyTargets(of:) -> [Weekday: Duration]` | D3: the even split with leftover seconds to the earliest active days (in `firstWeekday` order), or the flexible values; inactive days 0 |
| `HolidayRules` | `applicable(_ holidays: [PublicHoliday], in region: HolidayRegion) -> Set<DayKey>` | D15: nationwide, or listing the region's code; "whole country" = nationwide only |
| | `subdivisions(in: [PublicHoliday]) -> [String]` | the sorted, distinct region codes found in a country's data (D15, D19) |
| `DailyTarget` | `target(on: DayKey, settings:, holidays: Set<DayKey>, overrides: [DayKey: Duration], daysOff: [DayKey: DayOffKind], calendar:)` | vacation or sick marker → 0 (D27); else the unmarked target: override if any (D20), else 0 on a holiday when `adjustsQuota` (D15), else the weekday's daily target (a TOIL marker keeps it); `status(on:)` adds the kind and whether it is a public holiday |
| `DayOffRules` | `canMark`, `skipReason`, `expand(from:to:)`, `rows`, `counts` | D28, D30: which days a range marks and why it skips the others, the merged rows and the per-year counts of the card |
| | `weeklyTarget(containing: Date, …)` | sum of `target(on:)` over the calendar week (D3 sums exactly when nothing is adjusted) |
| `CapacitySummary` | `make(settings:, holidays:, today:, calendar:)` | the four tiles: weekly target + active days; daily pace (average active day) + distribution; next holiday on an active day (date, week number, −hours) or "None"; daily rest (D8) |
| `LoggedTime` | `today(entries:, session:, at:, calendar:)` | D21 |
| `OvertimeRules` | `days(entries:, today:, calendar:)`, `accrued(entries:, targets:, days:, calendar:)` | D25: the counted days and the balance without the seed |
| | `months(entries:, targets:, counted:, ending:, count:, calendar:) -> [MonthOvertime]` | D25: per calendar month ending with `ending`, logged, target and logged − target over the month's counted days; `nil` for a month with none; the earlier counted days as one more value, so seed + earlier + months = balance |
| `LunchRule` | `proposedDeduction(for: ActiveSession, at:) -> Duration?`, `pause(lasting:in:at:calendar:) -> Pause` | D9; `nil` when the rule is off; where the deduction goes |
| `Automation` | `lunchApplies`, `lunchDecision(for: ActiveSession, at:, calendar:) -> LunchDecision` | D6, D34: the one answer for every commit path |
| `ReminderPlanner` | `plan(session:, settings:, now:) -> [PlannedReminder]` | D7, D13: a break reminder at each multiple of *work* after the last boundary, within the horizon; none for a paused session or with automation off |
| `IdleRules` | `idleStart(lastInput:, sleepStart:)`, `shouldPrompt(idle:, threshold:)`, `merge(_:_:)` | D10, D11 |
| `HolidayRefreshRules` | `yearsToFetch(region:, cachedYears:, lastAttempt:, today:, calendar:)` | D17 (d): the current and next year when missing, at most one attempt per day |
| `UpcomingHolidays` | `next(_ count: 3, from:, holidays:, activeDays:, …)` | the screen's "Upcoming Observed Days": applicable holidays on active days, with the day's target ("−8.0h") when adjusting |

### Services and ports

```swift
/// Fetches holiday data (ChronoSystem: `NagerHolidayClient`, the only `URLSession` user, D16; Fakes: fixtures).
public protocol HolidaySource: Sendable {
    func countries() async throws(HolidayFetchError) -> [HolidayCountry]                          // code, name
    func holidays(year: Int, countryCode: String) async throws(HolidayFetchError) -> [PublicHoliday]
}

public enum HolidayFetchError: Error, Equatable, Sendable {
    case offline, timedOut, httpStatus(Int), invalidResponse, tooLarge, unknownCountry
}

/// The local holiday cache (D18). GRDB and in-memory, with contract tests like every store.
public protocol HolidayStore: Sendable {
    func countries() async throws -> [HolidayCountry]
    func replaceCountries(_ countries: [HolidayCountry]) async throws
    func holidays(countryCode: String, years: ClosedRange<Int>) async throws -> [PublicHoliday]
    func replaceHolidays(_ holidays: [PublicHoliday], countryCode: String, year: Int, fetchedAt: Date) async throws
    func cachedYears(countryCode: String) async throws -> [Int: Date]                          // year → fetchedAt
    func observeHolidays(countryCode: String) -> AsyncThrowingStream<[PublicHoliday], any Error>
}

/// Delivers break reminders and the idle prompt (ChronoSystem: UserNotifications; Fakes: recorder).
public protocol ReminderCenter: Sendable {
    func authorization() async -> ReminderAuthorization
    func requestAuthorization() async -> ReminderAuthorization
    func replacePlanned(with reminders: [PlannedReminder]) async     // cancels the rest
    func showIdlePrompt(_ prompt: IdlePrompt) async
    func withdrawIdlePrompt() async
    func idleAnswers() -> AsyncStream<IdleAnswer>                    // .keep, .removeIdle, .split, with the prompt id
}

/// HID idle seconds and sleep/wake (ChronoSystem: CGEventSource + NSWorkspace; Fakes: scripted).
public protocol IdleSource: Sendable {
    func secondsSinceLastInput() -> Duration
    func sleepEvents() -> AsyncStream<SleepEvent>                    // .willSleep(Date), .didWake(Date)
}

/// Per-day target overrides (D20). GRDB and in-memory, with contract tests like every store.
public protocol TargetOverrideStore: Sendable {
    func overrides(in interval: ClosedRange<DayKey>) async throws -> [DayKey: Duration]
    func setOverride(_ target: Duration?, for day: DayKey) async throws          // nil removes
    func observeOverrides(in interval: ClosedRange<DayKey>) -> AsyncThrowingStream<[DayKey: Duration], any Error>
}
```

- `DayOffStore` (D29) has the same shape as `TargetOverrideStore`: `daysOff(in: ClosedRange<DayKey>) -> [DayKey: DayOffKind]`, `setDaysOff(_ kind: DayOffKind?, for days: [DayKey])` (nil removes; one transaction) and `observeDaysOff(in:)`.
- `TargetOverrideStore`, `HolidayStore` and `DayOffStore` join `Stores` as `targetOverrides`, `holidays` and `daysOff`.
- `SettingsStore` gains `observeValue(_:for:) -> AsyncThrowingStream<T?, any Error>` (GRDB `ValueObservation` on the key's row; the fake emits on `setValue`), so a save updates the footer, the tracker ring and the planner at once.
- `HolidaySync` (`actor`, `ChronoCore/Schedule`): the only caller of `HolidaySource`. It performs D17's fetches, writes the cache, and publishes the state the screen shows (idle, fetching, failed with the last success time). Concurrent requests for the same country-year share one fetch.
- `DailyTargetService` (`actor`, `ChronoCore/Schedule`): combines settings, overrides, day-off markers and cached holidays into `target(on:)`, `status(on:)`, `statuses(in:)`, `targets(in:)`, `weeklyTarget(containing:)`, `observeTargets(in:)` and `observeStatuses(in:)` for every consumer module. It is the one public way to ask for a target. It never fetches: it reads the cache only.
- `ScheduleAutomation` (`actor`, `ChronoCore/Schedule`): started once by the composition root. It observes the session and the settings; re-plans break reminders (D13); runs the idle loop only while a session runs (D10); turns answers into `TimerService` calls (D11); and asks `HolidaySync` for the daily check (D17 d) on launch and day change.
- `IdleMonitor`'s polling waits with an injected `sleep`: `Task.sleep` on a `ContinuousClock` in the app, `ManualSleep` in tests, which step the loop one turn at a time. This is **not** timekeeping (timer-core's "Never" is about counting active time): every time comes from `TimeSource`, and the loop exists only while a session runs.

## Schema v4 (migration `"v4"`)

```sql
CREATE TABLE targetOverride (
  day           TEXT PRIMARY KEY NOT NULL CHECK (day GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  targetSeconds INTEGER NOT NULL CHECK (targetSeconds BETWEEN 0 AND 57600)
);

CREATE TABLE holidayCountry (                 -- D18: the API's country list
  code TEXT PRIMARY KEY NOT NULL CHECK (code GLOB '[A-Z][A-Z]'),
  name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 200)
);

CREATE TABLE holidayYear (                    -- one row per fetched country-year
  countryCode TEXT NOT NULL CHECK (countryCode GLOB '[A-Z][A-Z]'),
  year        INTEGER NOT NULL,
  fetchedAt   DATETIME NOT NULL,
  PRIMARY KEY (countryCode, year)
);

CREATE TABLE publicHoliday (
  countryCode      TEXT NOT NULL,
  year             INTEGER NOT NULL,
  day              TEXT NOT NULL CHECK (day GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  localName        TEXT NOT NULL CHECK (length(localName) BETWEEN 1 AND 200),
  name             TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 200),
  subdivisionCodes TEXT,                      -- JSON array, NULL = nationwide
  FOREIGN KEY (countryCode, year) REFERENCES holidayYear(countryCode, year) ON DELETE CASCADE
);
CREATE INDEX publicHoliday_country_day ON publicHoliday(countryCode, day);
```

Settings need no schema: they are one row in `setting`. Only `Public` holidays are stored (D15). The same day may hold two rows (two regional holidays); that is allowed.

## Schema v5 (migration `"v5"`)

```sql
CREATE TABLE dayOff (
  day  TEXT PRIMARY KEY NOT NULL CHECK (day GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  kind TEXT NOT NULL CHECK (kind IN ('vacation', 'sick', 'timeOffInLieu'))
);
```

Append-only, like v4. A later optional `hours` column would allow half days (deferred).

## Screens

All views live in `ChronoFeatures/Schedule/`. View models: `ScheduleScreenViewModel` (the stored value, instant changes, reset, permissions), `WorkweekEditor` and `LunchEditor` (the dialogs' copies, validation and footers, D32, D33), `HolidaysViewModel` (pickers, refresh state, upcoming days), `WorkTargetViewModel` (footer), `IdlePromptViewModel` (the in-app alert).

**Header:** breadcrumb "Preferences › Settings", title "Settings", subtitle; Reset Defaults (secondary pill, asks first, D1) at the right end of the title block, level with the subtitle, and under it where the column is too narrow. No Save button. Write errors show an alert (D1).

**Layout:** one column, at most 760 pt wide and centred: the header, the summary strip, a tab bar, then the chosen tab's cards. The tab is kept in `ScheduleScreenViewModel.tab` (`SettingsTab`), so it survives leaving the screen; it starts on Workweek & Overtime. Cards from other modules come in through `ScheduleScreen`'s slots (`breaks`, `appearance`, `shortcuts`), filled by the composition root. Everything applies at once (D1).

**Dialogs:** one sheet layout, `SettingsDialog`, for D32 and D33: a header with title, subtitle and ✕; the rows; a footer with the preview or the reason Apply is disabled, **Cancel** and **Apply**.

**Summary strip:** from `CapacitySummary` and the overtime balance, computed from the stored value (a workweek change is previewed in its dialog's footer, D32): Weekly (37h 30m), Pace (7.5 h/day, in the accent), Active (5 active days), Overtime (+176h 52m), and at the end "Next holiday: Dec 25 · Christmas Day" (the week and the hours it removes as a tooltip; "None" without a region). One row where it fits, else two.

**Tabs** (segmented, symbol and name):
- *Workweek & Overtime*: the *Workweek & Capacity* card, a summary with Configure (D32). Then the *Overtime* card (D25).
- *Breaks & Nudges*: *Automatic Breaks & Ergonomics* with its master switch (D6): Lunch Deduction ("Deduct 45m after 5.0 continuous hours", Configure opens D33's dialog), System Idle Threshold (menu of D10's options), Micro-Break Rhythm (four tiles: the three presets and None, D7; under the title the daily rest of D8, "about 1h 20m of breaks on an average day", or "No break reminders while you work."), and the notification-permission row when needed (D14). Then automation's *Workday Nudges*.
- *Holidays*: *Statutory Holidays*: a country picker (searchable, from the cached list, fetched on first open per D17 a) and a region picker ("Whole country" plus the codes found, named per D19); the line "13 public holidays in 2026"; "Adjust weekly quota for holidays" switch with "Reduces weekly capacity by 8.0h per observed holiday" (the average active day). With a region, *Upcoming Observed Days*: the next three with the year range of the list, a status line "Updated 5 Dec 2026 · Refresh" or the failure text with Retry (D17), and the credit "Holiday data: Nager.Date". Country, region and the switch apply at once; a new country is fetched as it is picked (D17 b), and the picker shows the region list once the data is there.
- *General & Shortcuts*: app-shell's *Appearance* (theme cards), *New Entries* (default title), and menu-bar's *System & Shortcuts* (launch at login and the quick-start shortcut, menu-bar D3, D18).

**Footer slot** (D22): `WorkTargetCard` in `ShellContent.sidebarFooter`.

**Idle alert** (D11): attached to the main window's root by the composition root, driven by `IdlePromptViewModel`.

**Wiring** (`App/`): builds `HolidaySync`, `DailyTargetService` and `ScheduleAutomation` with the system adapters, or with fakes under `-ChronoInMemoryStore YES`, so UI tests never touch the network or see a permission prompt. It fills `screens[.schedule]` and `sidebarFooter`, and keeps the screen view model for the app's lifetime, so the chosen tab survives leaving the screen. It builds the app's **one** `OvertimeViewModel` (D25), with `analytics`' months, follows it for the app's lifetime and moves it on at every day change; the sidebar footer, the Schedule screen's Overtime card and `analytics` read that one, so they always agree and the history is read once per change. The menu-bar panel's `WorkTargetViewModel` gets none: it shows no balance.

## Code Style (additions)

```swift
public enum WorkweekRules {
    /// The even split, in whole seconds. Leftover seconds go one each to the earliest active days, so the days
    /// always add up to the weekly target exactly (D3).
    public static func evenSplit(of weekly: Duration, over days: [Weekday]) -> [Weekday: Duration] {
        guard !days.isEmpty else { return [:] }
        let total = weekly.wholeSeconds
        let (share, leftover) = total.quotientAndRemainder(dividingBy: Int64(days.count))
        return Dictionary(uniqueKeysWithValues: days.enumerated().map { index, day in
            (day, .seconds(share + (index < leftover ? 1 : 0)))
        })
    }
}
```

- Every limit, default, option and preset is a named constant in `ScheduleLimits`, `ScheduleDefaults`, `IdleThreshold`, `BreakRhythm` (NFR MN2); notification identifiers and category/action ids in `ReminderID`; the API host, paths, timeout and size cap in `NagerAPI` (NFR MN4).
- `DurationFormat.decimalHours` (`8.0h`, `37.5h`, locale-aware) joins `ChronoCore/Format`. Times of day use `Date.FormatStyle` with the locale's 12/24 h (NFR MN6).
- `LogCategory.schedule`: save, reset, permission results, reminder plans (counts and times), idle detections (durations) and answers, and holiday fetches (country, year, status, row count, duration) at `.notice`; failures at `.error` (NFR QA5, QA9).

## Testing Strategy (additions)

No test touches the real network. `NagerHolidayClient` is tested through a `URLProtocol` stub serving recorded fixtures (a real 2026 `DE` response, the country list) and broken ones.

| Level | Location | Covers |
|---|---|---|
| Model | `ChronoCoreTests/Schedule/ScheduleSettingsTests` | Every validation case and boundary (D2–D5, D9, region codes); Codable round-trip; defaults are valid |
| Rules | `ChronoCoreTests/Schedule/*` | Even split (40/5, 37.5/5, 40/3, 37.5/7 summing exactly); Flexible mismatch; `HolidayRules` (nationwide, regional, whole country, non-`Public` excluded); `DailyTarget` precedence (override > holiday > weekday), with adjust on and off, and across DST; `weeklyTarget` with a holiday; `CapacitySummary` (design values, D8 for all three presets and None); `LoggedTime` (entry crossing midnight, running session); `LunchRule` (below threshold, a long enough pause, a too-short pause, automation off); `ReminderPlanner` (after start and after a resume, repetition, horizon, paused → nothing); `IdleRules` (sleep vs input, merge); `HolidayRefreshRules` (missing years, already tried today, December fetch of next year); `UpcomingHolidays` |
| Adapter | `ChronoSystemTests/NagerHolidayClientTests` | Decoding the fixtures; `global`/`counties`/`types` mapping; only `Public` kept; HTTP 404 → `.unknownCountry`, 5xx → `.httpStatus`; malformed JSON, a bad date, an over-long name, a bad code → `.invalidResponse`; > 1 MB → `.tooLarge`; timeout and offline; the request has no cookies or extra headers and its URL contains only the year and country code |
| Service | `ChronoCoreTests/Schedule/HolidaySyncTests`, `ScheduleAutomationTests` | With fakes and `FixedTimeSource`: each D17 trigger fetches exactly what it should, a failure keeps the cache and reports the last success, two simultaneous requests make one fetch, nothing is fetched without a region; reminder plans are replaced on start, pause, commit and save and cleared without a session; scripted idle → prompt → each answer calls the right `TimerService` command; a paused or replaced session drops the prompt; two idle periods merge; nothing polls without a running session |
| Contract | `ChronoDataTests/TargetOverrideStoreContractTests`, `HolidayStoreContractTests`, `SettingsStoreContractTests` | On `.grdb` and `.inMemory`: overrides set, replace, remove, range query, observation; holidays replace per country-year atomically, keep other years, report `cachedYears`, observe; `observeValue` emits at once and within 1 s of `setValue` |
| Migration | `ChronoDataTests/MigrationTests` | `"v4"` from a v3 fixture; everything else unchanged; `CHECK` limits match `ScheduleLimits`; `foreign_key_check` empty |
| View model | `ChronoFeaturesTests/Schedule/*` | Each instant change writes once from the stored value; a failed write rolls back; two quick changes end on the second; the dialogs' editors (copy, preview, validation incl. the lunch start, Cancel writes nothing, Apply writes only its fields onto a value changed meanwhile, off-preset lunch chips); Reset Defaults asks and keeps the seed; unreadable stored value, permission row, holiday card states (no region, fetching, fetched, failed with Retry, offline with cache), region names (D19), the workweek summary line, footer values and day-off text |
| Days off | `ChronoCoreTests/Schedule/DayOff*Tests`, `ChronoDataTests/DayOffStoreContractTests`, `MigrationV5Tests` | `DailyTarget` precedence (kind × override × holiday × adjust), `canMark`, range expansion with skips, merged rows, the balance examples of D27, DST days; the store on `.grdb` and `.inMemory` (range, replace kind, remove, observe, atomic write); `"v5"` from a v4 fixture; `status`, `statuses` and `observeTargets` on a marker change; the restore check reads `dayOff` back |
| Rendering | `ChronoFeaturesTests/ScheduleRenderingTests` | Screen (each tab, Even, Flexible with mismatch, automation off, holidays failed), footer card and idle alert, both themes |
| UI smoke | `AppUITests/ScheduleFlowTests` | ⌘, opens the screen; Configure, the 37.5 h preset, Apply; the footer reads `/ 7h 30m`; on the Holidays tab choose Germany / DE-BY from the fake source; with `performAccessibilityAudit()`. Runs with fake holiday and reminder adapters |

## Boundaries (differences from foundation and timer-core)

- **Always:**
  - Ask `DailyTargetService` for a target; no other module computes one.
  - Change a session only through `TimerService`, and only after the user answered a prompt.
  - Go to the network only through `HolidaySync` → `NagerHolidayClient`, only on D17's triggers.
  - Request Notifications access only from a user action (D14), never at launch.
- **Ask first:**
  - Pausing or committing a session automatically for any reason (timer-core boundary).
  - Adding a break `PauseKind` (D7 keeps breaks as reminders).
  - Any other host, endpoint, request parameter or header; any further entitlement.
- **Never:**
  - Send user data over the network: no entries, tags, settings, identifiers or analytics. The request carries only a year and a country code.
  - Apply a lunch deduction or remove idle time without the user's confirmation. For lunch, choosing Auto-deduct in its dialog is that confirmation (D34); nothing else turns it on, and the default is Ask first.
  - Fetch on a timer, in the background, or while no region is chosen.
  - Poll anything while no session runs.

## Implementation notes

- The "IdleMonitor" of D10 is two types: `IdleTracker` (pure: readings and sleep in, finished periods out) and the polling task inside `ScheduleAutomation`.
- An idle absence is only noticed if a 30 s check lands inside it past the threshold, so one that ends within 30 s of the threshold can be missed.
- The question never starts before the last start or resume of the session, is withdrawn at launch (it does not survive quitting), and is dropped when the session is paused, stopped or replaced, or automation is switched off. The next idle absence merges into an unanswered one.
- The in-app alert is attached to the main window whether or not Chrono is frontmost; Esc is Keep. The notification is sent too. Clicking the notification itself decides nothing; dismissing it is Keep.
- Reminders are planned again when notification permission arrives.
- Not exercised by any test, because they need the real Mac: the notification system (delivery, actions, permission prompt), real idle readings and sleep, and a live holiday fetch. A launch with the real adapters on an in-memory store ran without errors.

**Unverified, by hand** (with a real build):
- Notifications: turn automation on (the switch is a change on the screen, D14), allow notifications, run a session and check a break reminder arrives (ad-hoc signing could get in the way); then check the three actions of the idle notification. With notifications denied, the card's button must open System Settings › Notifications.
- Idle and sleep: run a session, leave the Mac untouched past the threshold, come back and answer the question; repeat with the lid closed.
- Holidays: choose a country and region; picking the country makes the first real request to `nagerholidays.com`.
- Energy: with no session running, Chrono's row in Activity Monitor's Energy tab should be idle.

## Success Criteria

1. With no stored value, the screen shows the defaults: Mon–Fri 8.0h, 40.0 hrs, Even, 09:00–17:30, lunch 45m after 5.0h, idle 5 min, Standard, no holiday region, and the capacity tiles "40h 00m · 5 active days", "8.0 h/day · Even allocation", "Next Holiday · None", "Daily Rest 1h 20m".
2. Applying (D1, D32): changing the idle threshold, rhythm, master switch, country, region or "Adjust" writes one `setting` row at once, and the footer and reminders follow within 1 s; a default title is stored on Return or when the field loses focus, not per keystroke. The Workweek card reads "Mon–Fri · 40.0h/week (8.0h/day even) · Core 09:00–17:30"; Configure, the 37.5 h preset, and the dialog's footer reads "5 days · 7.5h/day avg" with nothing written; Cancel or Esc stores nothing; Apply writes one row, the card reads 37.5h/week and the footer `/ 7h 30m` within 1 s. While the dialog is open, ⌘1 doesn't leave Settings; an idle threshold stored meanwhile survives the Apply. In the dialog, a core window of 13:00–17:30 with lunch at 12:00 names the conflict and disables Apply. Reset Defaults asks; confirming writes the defaults in one write and keeps a seed of 37:20. The screen has no Save Changes, "Unsaved changes" or draft bar.
3. Even split (D3): 37.5 h over 7 days gives days that add up to exactly 135,000 s. Flexible: in the Workweek dialog, Mon–Thu 9 h and Fri 3 h with a 40 h target shows "39.0 of 40.0 h · 1.0 h left" and Apply stays disabled; Fri 4 h enables it.
4. Targets: with Mon–Fri 8 h, a holiday on Wednesday and adjust on, Wednesday's target is 0 and the week's 32 h; with adjust off, 8 h and 40 h; an override of 6 h on that Wednesday wins (6 h, week 38 h); removing it restores 0. A Saturday holiday changes nothing.
5. Footer: 6h 40m logged today (one 6h 10m entry and a running session at 30 min), target 8 h → "6h 40m / 8h" with the accent dot; a minute later "6h 41m / 8h". On Saturday with no target: "… / day off".
6. Break reminders (D7): a session started 09:00 with Standard plans reminders at 09:50, 10:40, … up to 12 h ahead; pausing at 09:30 and resuming at 09:40 re-plans the first one to 10:30; committing removes all.
7. Idle (D10, D11): a session runs from 09:00; the fake source reports no input from 11:00 and input again at 11:32. A prompt for 11:00–11:32 appears; Remove Idle Time gives an `idle` pause 11:00–11:32; Split Here commits 09:00–11:00 and starts an empty session; Keep changes nothing. A sleep from 12:00 to 12:20 with a 5 min threshold prompts the same way. With the session paused at 11:10, no prompt appears. With no session, the monitor doesn't run.
8. Lunch (D9, D33, D34): a 6 h session without pauses → 45 min proposed; with a 50 min pause → `nil`; with a 30 min pause → 45 min; a 4h 50m session → `nil`; automation off or the lunch switch off → `nil`. The dialog shows on, 5.0h, 45m, Ask first, 12:00 by default; 6.0h and 30m then Cancel store nothing, Apply stores both in one write and the row reads "Deduct 30m after 6.0 continuous hours"; a stored 5.5 h shows a selected "5.5h" chip. With the switch off, no path asks about lunch and Log Default Workday adds no lunch pause. Settings stored before read on and Ask first. Auto-deduct: ⌘↩ on a 6 h session without pauses logs 5h 15m active with no question, in the main window and the menu-bar panel; `open chrono://stop`, a switching start from a Shortcut and the overnight Stop log with the deduction and open no panel; a session too short to keep is still discarded first; back on Ask first every path asks again.
9. Holidays (D15–D19), with the recorded 2026 `DE` fixture: choosing Germany and Bavaria (`DE-BY`) and saving fetches 2026 and 2027 once; Epiphany (6 Jan, `DE-BW`/`DE-BY`/`DE-ST`) applies, a holiday listed only for other states does not, and "Whole country" keeps only nationwide ones. Switching the region to `DE-BE` offline works from the cache. A failed refresh keeps the cached holidays and shows the last update date with Retry. In December, the first launch of the day fetches the next year if it is missing, and a second launch that day doesn't try again.
10. Network (D16): the client's requests (seen by the `URLProtocol` stub) go only to `https://nagerholidays.com/api/v3/…`, carry no cookie or extra header, and contain only the year and country code. `grep -rn URLSession Packages/ChronoKit/Sources App` finds only `NagerHolidayClient.swift`, which `CONSTRAINTS.md` lists as a B8 exception. `codesign -d --entitlements -` on a build shows `com.apple.security.network.client` and no calendars entitlement.
11. Migration `"v4"` adds the four tables; v3 data is unchanged; `foreign_key_check` is empty.
12. Energy (NFR QA2): with no session, no schedule task wakes (verified in `ScheduleAutomationTests` with the scripted source and once by hand with Activity Monitor). Performance: `DailyTargetService.targets(in:)` for a year in under 20 ms with 50 overrides and two years of cached holidays. Measured once and recorded in `CONSTRAINTS.md`.
13. Days off (D26–D31): Mon–Fri 8 h with 3–14 Aug marked vacation, the sheet says "10 days will be marked" and names the skipped weekend days, and both weeks' targets are 0. A holiday in the range is skipped with adjust on and marked with adjust off. A Wednesday marked sick with a 6 h override has target 0, and removing the marker restores 6 h. A Wednesday marked TOIL with nothing logged has target 8 h, the balance falls by 8 h, the footer reads `0h / 8h · TOIL` and the week reads 0 h of 40 h. A Saturday can't be marked. 2 h logged on a vacation day is allowed and adds 2 h to the balance. Removing a marker restores the computed target everywhere within 1 s. A range over days that have entries shows the warning and still saves (`timeline` D24); marking one such day from the timeline asks first. Migration `"v5"` adds `dayOff`, v4 data is unchanged, `foreign_key_check` is empty, and backup → restore round-trips the markers.
14. Lunch start (D9): with automation on, a start of 12:30 is accepted, 08:45 (outside the window) and 17:15 (the pause would end after the window) are refused with `.lunchStartOutOfRange`; older stored settings read 12:00; with automation off the stored start is not validated.
15. `make check-task` is green; `ChronoCore`/`ChronoData` coverage ≥ 95% and the schedule view-model files ≥ 90%; no new B1–B20 or floor finding beyond the recorded B8 exception; every string in the catalog and every identifier a typed constant; `SPEC-persistence.md` and the capability map (interpretations 4, 7, 14 and 16 confirmed) are updated.

## Out of Scope (Deferred)

- **Overtime alerts** (D12): removed from V1.
- **Taking a break from the reminder** (pausing with a `break` pause kind): D7 keeps reminders only; it needs a migration and touches exports.
- **Custom break rhythms** beyond the three presets.
- **Enforcing the core work window** (reminders only inside it, or shading in `tracker`): stored for `timeline` and later use.
- **Auto-pause on idle**: not in V1 (map interpretation 4).
- **A notice when a lunch was deducted automatically** (D34): the entry's active time shows it; a toast can come later.
- **Region names outside Germany** (D19), and holiday sources other than Nager.Date.
- **Per-week weekly-target overrides** (only per-day overrides, D20).
- **Half days** (a marker with hours), a **vacation allowance** (days left this year) and carry-over, recurring or imported absences and calendar subscription (map interpretation 10): only the counts per year are shown (D30).

## Open Questions

None.

**Terms of service, read 2026-12-05** (`https://nagerholidays.com/legal/termsofservice`, last updated 2023-09-15): "The Web API can be used for private or non-profit projects. For commercial purposes we require active sponsorship." and "It is not allowed to use the holiday information to publish or operate your own holiday portal." No key, rate limit, attribution or caching rule. Chrono is private, so D15 stands and the fallback isn't needed.
