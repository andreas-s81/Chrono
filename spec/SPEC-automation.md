# Spec: automation

Status: implemented; the UI flows pass. See "Unverified" for what they cannot reach.

Module id: `automation` (capability map row 14). Depends on: `timer-core`, `schedule`, `tags`, `menu-bar`. Inherits `SPEC-foundation.md`; only differences and additions are written here.

No design screen exists for this module. The one card it adds follows the Settings cards (`SPEC-design-system.md` components).

## Objective

Make starting and stopping happen at the right moment with less remembering. Chrono nudges you when you probably forgot (to start in the morning, to stop in the evening), and other tools can drive the timer: Shortcuts automations (Focus, Wi-Fi, Bluetooth, display, time of day), Spotlight, Raycast, Stream Deck and scripts.

**In scope:**
- the **morning nudge**: on the first unlock or wake of a workday, with nothing tracked yet, a notification offering to start;
- the **evening nudge**: a session still running after the core work window ends;
- the **overnight stop**: when the idle prompt covers a sleep or absence that began after the core window or crosses midnight, it offers to stop the session at the moment you left;
- **App Intents** for start, stop, pause, resume, toggle and the current session, plus App Shortcuts phrases;
- a **`chrono://` URL scheme** with the same commands;
- a **Workday Nudges** card on Settings' Breaks & Nudges tab that turns each nudge on and off.

**Not in scope:** starting or stopping without being asked (every nudge is a suggestion; map interpretation 4 still holds); app-, calendar-, microphone- or location-based signals; a learned title or tag for the morning start; x-callback-url replies; Discard or delete from outside Chrono; widgets and Control Center controls.

## Decisions

You decided D1 (a new module), D3 (the morning Start begins a session now), D5–D6 (evening and overnight are the only stop nudges) and D11 (start while running switches); the others were proposed and approved as written.

| # | Question | Decision |
|---|---|---|
| D1 | Where it lives | A new module, `automation`. `schedule` keeps its reminders and idle prompt; this module adds its nudges beside them and changes the idle prompt only as D6 says. |
| D2 | Morning nudge: when | When the screen is unlocked or the Mac or display wakes (`com.apple.screenIsUnlocked`, `NSWorkspace.didWakeNotification`, `screensDidWakeNotification`), or when Chrono launches, and **all** of these hold: today is a workday (`DailyTargetService.status(on:)` has a target above zero: not a holiday, not a day off); no session exists; nothing is logged today; the time is between core-window start − `MorningNudge.earlyLead` (1 h) and core-window end; no morning nudge was shown today. "Shown today" is stored as a day key so it survives a relaunch. |
| D3 | Morning nudge: content | "Good morning. Start tracking?" with **Start** and **Not Today**. **Start** starts a session at the moment you press it, with the default title (schedule D24) and no tags; you rename and tag it later in the tracker or the panel. **Not Today** marks the day as nudged. Dismissing does nothing more: it stays marked as shown. A session started any other way withdraws the notification. |
| D4 | Notification permission | One permission for the whole app, schedule D14's `NotificationAccess`: asked when you turn a nudge on in the card (D13), never at launch. Given here, on the schedule card or in System Settings, it reaches both cards, the break reminders and the nudges. Denied: the card shows schedule's "Notifications are off" row. Nothing falls back to an in-app alert: a nudge seen only when Chrono is already in front has no point. |
| D5 | Evening nudge | While a session **runs** (not paused), a notification is scheduled ahead (`UNNotificationRequest` with a time-interval trigger, as schedule D13 does) for today's core-window end + `EveningNudge.grace` (30 min): "Still tracking 'Title' (8h 12m). Stop now?" with **Stop** and **Keep Running**. It is planned again on every session change and settings save, removed when no session runs, and shown at most once per session per day: **Keep Running** or a dismissal stops further evening nudges for that session today. It fires on every day, workday or not: a timer running into the evening is the case either way. A session started after that point gets no evening nudge that day. |
| D6 **!** | Overnight stop (changes schedule D11) | When the idle prompt's away time **starts after today's core-window end + grace (D5) or crosses midnight**, the prompt offers a fourth answer, **Stop at 18:30**: the session is logged as ending when you left (`TimerService.commit(endingAt:)`, below), and nothing runs afterwards; lunch is handled as D7 says. In that case it comes first: on the notification as **Stop When I Left** (a notification's action titles are registered once, so they can't name the time) and as the main-window alert's default button, **Stop at 18:30**. The other three answers stay. All other idle prompts are as they are. Governed by schedule's master switch (D6), not by the card, because it is part of the idle prompt. |
| D7 **!** | Stopping from outside (lunch and too short) | **Stop** from a nudge, an intent or a URL logs the session. If it is shorter than `minimumCommittable` it is discarded, as timer-core D2's switch already does. Lunch follows schedule's `lunchDecision` (schedule D34). On `.ask`, nothing is logged from outside: Chrono opens the menu-bar panel with tracker D8's question, because map interpretation 14 says the deduction never applies silently, and an intent returns "Chrono is asking about the lunch deduction". On `.deduct` (Auto-deduct, which you chose in schedule's lunch dialog) the session is logged with the deduction and no panel opens. |
| D8 | App Intents | `StartTimerIntent` (optional title, the default title of schedule D24 without one; optional tag as a `TagEntity`), `StopTimerIntent`, `PauseTimerIntent`, `ResumeTimerIntent`, `ToggleTimerIntent` and `CurrentSessionIntent` (returns title, tag names, active time and state, so a shortcut can branch on it). None opens a window (`openAppWhenRun = false`). `TagEntity` lists tags that are not archived, found by name or short code. An `AppShortcutsProvider` adds the phrases "Start tracking in Chrono", "Stop tracking in Chrono" and "Pause Chrono". Errors are `TimerError` and the intent errors of D10, as localized messages. |
| D9 **!** | Where the intent types live | The `AppIntent` structs are in `App/Intents/`: they declare parameters and call `AutomationCommands` (ChronoCore), with no logic of their own, so `App/` stays wiring (foundation). Metadata extraction is reliable for the app target; a package target would need `AppIntentsPackage`. The intents get `AutomationCommands` through `AppDependencyManager`, which the composition root fills once at launch. This is Apple's injection point for intents, not a singleton of Chrono's own: the rule against singletons holds for Chrono's code. |
| D10 | URL scheme | `chrono://start?title=…&tag=…`, `chrono://stop`, `chrono://pause`, `chrono://resume`, `chrono://toggle`. Without a `title` (or with a blank one) the session gets the default title (schedule D24). `tag` is a name or short code, case-insensitive, and may repeat. An unknown command, an unknown or archived tag, or a title over tracker D5's 500 characters changes nothing and posts a notification saying why (a URL has no other way to answer). Handled by `NSApplicationDelegate.application(_:open:)` and parsed by a pure `AutomationURL`. |
| D11 | Start while a session exists | **Switch**: the running session is logged and the new one starts in one transaction (timer-core D2, `TimerService.start`). The same for intents and URLs. Under D7 a lunch question (`.ask`) stops the switch and asks; Auto-deduct switches with the deduction. |
| D12 | Safety of the URL scheme | Any app can open a `chrono://` URL without asking, and a web page can after the browser asks. The commands can only start, stop, pause or resume: none reads data out, discards or deletes. Nothing is added to protect against this beyond D7's question. |
| D13 | The Nudges card | On Settings' Breaks & Nudges tab, under schedule's "Automatic Breaks & Ergonomics", titled "Workday Nudges", through `ScheduleScreen`'s `breaks` slot: **Morning nudge** and **Evening nudge** switches, applied and saved at once under their own key, like everything on that screen (schedule D1), both **on** by default. The line explaining that Shortcuts, Spotlight and `chrono://` links can control the timer is on menu-bar's Quick Start & Automation card (menu-bar D3). Setting `automation.nudges` (`NudgeSettings`, `Codable`). Missing: both on. Unreadable: both on, logged, left as stored until you change it. No migration. |
| D14 | Notification delegate | `UNUserNotificationCenter` has one delegate. `UserNotificationReminderCenter` stays the delegate and passes responses in the nudge categories (`NudgeID`) to the nudge center, so schedule and automation never replace each other's handler. |
| D15 | UI tests | The in-memory launch uses a fake nudge center and a scripted unlock source. `-ChronoOpenURL <url>` (honoured only with `-ChronoInMemoryStore YES`) hands a URL to the handler at launch, because XCUITest cannot open a custom scheme reliably. |

## Design

**`ChronoCore/Automation`** (pure, plus two actors):
- `AutomationCommand`: `.start(title: String?, tags: [TagReference])`, `.stop`, `.pause`, `.resume`, `.toggle`. `TagReference` matches a name or short code, ignoring case.
- `AutomationURL.parse(_ url: URL) -> Result<AutomationCommand, AutomationURLError>` and `url(for:)`, its inverse (D10).
- `AutomationCommands` (`actor`): runs a command against `TimerService`, `TagStore` and the lunch rule; returns `.done(ActiveSession?)`, `.askedAboutLunch(endingAt:)` or throws `AutomationError` (D7, D11). `stop(endingAt:expecting:)` for nudges and the overnight Stop; `summary()` and `startableTags()` for the intents. It is the only way intents, URLs and nudge actions touch the timer, and it implements `IdleStopHandler`.
- `AutomationLinks`: opens a URL, or reports why not through `NudgeCenter.reportRefused` (D10).
- `MorningNudgeRules.shouldNudge(_ state: MorningNudgeState, calendar:)` (D2).
- `EveningNudgePlanner.plan(session:, window:, isEnabled:, dismissed:, now:, calendar:) -> PlannedNudge?` (D5).
- `NudgeSettings` (with `load(from:)`), `MorningNudge.earlyLead`, `EveningNudge.grace`, the setting keys `automation.nudges` and `automation.morningNudgeShown` (NFR MN2/MN4).
- `NudgeAutomation` (`actor`): started once by the composition root. It observes the session, the schedule, `NudgeSettings`, `SessionEventSource`, day changes and `NotificationAccess` (D4); checks the morning nudge once at start (a launch counts as a return) and on every return; plans the evening nudge; and turns answers into `AutomationCommands` calls.
- Protocols with fakes: `SessionEventSource` (`returns() -> AsyncStream<Date>`: unlock, wake and display wake; `ManualSessionEventSource`) and `NudgeCenter` (show or withdraw the morning nudge, replace the planned evening nudge, report a refused command, `answers() -> AsyncStream<NudgeAnswer>`; `FakeNudgeCenter`). `NudgeWording` carries the words from ChronoFeatures.

**`ChronoSystem`**: `WorkspaceSessionEventSource` (distributed and workspace notifications); `UserNotificationNudgeCenter` and `NudgeID` (categories, actions, identifiers; responses are routed to it as D14 says, through `UserNotificationReminderCenter.route(to:)`).

**`ChronoFeatures/Automation`**: `NudgesCardViewModel` (loads and saves `NudgeSettings`, asks for permission through `NotificationAccess` and follows it), `NudgesCard`, and `AutomationNotifications` (the wording, and what intents say).

**`App/`**: `Intents/` (`IntentContext`, `TagEntity`, the six intents, `SessionEntity`, `ChronoShortcuts`; D8, D9), `AutomationWiring` (builds the commands before the schedule module, fills `AppDependencyManager`, starts `NudgeAutomation`), URL handling and the permission refresh on activation in `AppDelegate` (D4, D10, D15), and `App/Info.plist` with `CFBundleURLTypes` for `chrono`, set as `INFOPLIST_FILE` in `project.yml` and merged with the generated keys.

**Changes to other modules:**
- `timer-core`: `TimerService.commit(endingAt:deducting:expecting:)` with `TimerRules.ended`: the entry ends at the given time, which must lie between the session's start and now. A pause wholly after it is dropped and one crossing it is clipped. Shorter than `minimumCommittable`: `.tooShort` (D6).
- `schedule`: D11 gains D6's fourth answer (`IdleChoice.stop`, `IdlePrompt.offersStop`, a second notification category with four actions). `ScheduleAutomation` hands a Stop answer to an injected `IdleStopHandler` (a protocol in `ChronoCore/Schedule`, implemented by `AutomationCommands`), so `schedule` does not depend on `automation`; D5's "nothing in V1 enforces it" becomes "`automation` uses it for its nudges".
- `menu-bar` and `tracker`: `TimerControlsViewModel.requestLog(endingAt:)`, and a call on the menu-bar module that opens the panel with that question, for D7.

## Testing Strategy (additions)

| Level | Covers |
|---|---|
| Rules | `AutomationURL` (each command, encoded titles, repeated and unknown tags, too long, wrong host); `MorningNudgeRules` (each condition alone, the early lead, holiday, day off, relaunch on the same day); `EveningNudgePlanner` (start before and after the window end, pause, resume, Keep Running, a new session, DST); `TimerRules` for `commit(endingAt:)` (pauses after, crossing and before; too short; outside the session) |
| Service | `AutomationCommands` with fakes: start, switch, stop, too short discarded, lunch → asks and logs nothing, Auto-deduct → logs with the deduction and asks nothing, unknown tag; `NudgeAutomation` with scripted unlocks and `FixedTimeSource`: one nudge per day, none with a session or a logged entry, withdrawal on start, evening plan replaced on every change; the overnight idle prompt offers Stop, and its answer ends the entry at the idle start |
| Store contract | none (only a setting) |
| View models | card load, toggle, save, permission denied, unreadable setting |
| Rendering | the card in both themes; with notifications off |
| UI flow | `AutomationFlowTests`: `-ChronoOpenURL chrono://start?title=Review` → the tracker shows "Review" running; with a seeded session, `chrono://stop` → it is in today's log; a Nudges switch applies without Save; accessibility audits |
| By hand | see "Unverified" |

**Unverified** (to check by hand), most important first:
1. The intents appear in Shortcuts and Spotlight for an ad-hoc-signed build in `/Applications`, and a Focus automation runs them without opening a window. Checked so far: the build's `Metadata.appintents` lists all six intents and the three App Shortcuts.
2. The sandboxed app receives `com.apple.screenIsUnlocked`; without it, wake and display wake still trigger D2.
3. The notification actions arrive while Chrono is in the background, including after a relaunch.
4. The evening nudge arrives on time after the Mac slept through its trigger (it should be delivered on wake).
5. `open chrono://start` while Chrono isn't running launches it and starts the session; a lunch question from a URL or intent opens the panel without bringing the main window forward.

## Success Criteria

1. On a workday morning, the first unlock with nothing tracked shows one nudge; **Start** starts a session with the default title; there is no second nudge that day, also after a relaunch; none on a holiday or day off.
2. A session running 30 min past the core-window end gets one evening nudge; **Stop** logs it; **Keep Running** ends the nudges for that session today.
3. Coming back the next morning to a session that ran overnight, the idle prompt offers **Stop at <time you left>**, and the entry ends then.
4. Every intent and URL command works from Shortcuts, Terminal (`open chrono://…`) and the UI flow; start while running switches; a lunch proposal asks in the panel and logs nothing until answered, or with Auto-deduct logs with the deduction and opens no panel.
5. Bad URLs change nothing and say why.
6. `make check-task` green; view-model files ≥ 90%; catalog, typed identifiers, previews and rendering in both themes; no new boundary or floor finding.

## Open Questions

None.
