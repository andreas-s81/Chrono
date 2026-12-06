# Implementation Plan: schedule

Source spec: `spec/SPEC-schedule.md` (approved 2026-12-05). Module 6 of 13; built after `tags`, so it takes migration `"v4"`.
Written autonomously: the plan's human review is replaced by an advisor review (`tasks/decisions-autonomous.md`, G1).

## Terms of service check (spec "Open Questions")

Read 2026-12-05, `https://nagerholidays.com/legal/termsofservice` (last updated 2023-09-15): "The Web API can be used for
private or non-profit projects. For commercial purposes we require active sponsorship." and "It is not allowed to use the
holiday information to publish or operate your own holiday portal." No key, rate limit, attribution or caching rule is
stated. Chrono is a private, personal app, so the API is used as specified; the offline fallback isn't needed.

## Order and dependencies

```
T0 constraint + entitlement commit
T1 model + validation ── T2 pure rules ──┬── T4 HolidaySync, DailyTargetService
T3 stores + migration v4 + observeValue ─┘         │
T5 NagerHolidayClient (needs T1) ──────────────────┤
T6 screen: workweek, automation, capacity (first visible slice)
T7 screen: holidays card          T8 sidebar footer
T9 reminders, idle, ScheduleAutomation, idle prompt
T10 rendering, UI flow, performance, docs
```

## Decisions made in planning

- **B8 exception is code too.** `check-boundaries.sh` doesn't read the Exceptions table, so T0 narrows B8's `URLSession`
  match to skip exactly `NagerHolidayClient.swift`, beside the table row, in the same commit.
- **`Stores` gains `targetOverrides` and `holidays`** with no defaults, so no caller can silently get none.
- **Fakes for every adapter** (`HolidaySource`, `ReminderCenter`, `IdleSource`) live in `ChronoCore/Fakes`; the app uses them
  under `-ChronoInMemoryStore YES`, so UI tests never touch the network or a permission prompt.
- **Real adapters are not exercised against the live system in this session** (notifications permission, idle time,
  network): contract by tests with stubs; the by-hand items are listed for review.
- **Fixtures are recorded once** with `curl` from the two public endpoints (no personal data in the request).

## Risks

| Risk | Mitigation |
|---|---|
| Adding stores ripples through every `Stores(...)` call | Done in T3 alone, before any feature uses them |
| Notification and idle behaviour can't be seen without a person | Pure rules plus a scripted actor test cover the logic; adapters stay thin |
| A new migration reaching real data | The app is only launched in-memory in this session (D1) |
| `ScheduleAutomation` tests flake on time | All time from `ManualTimeSource`; the poll interval is injected, so tests step it |
