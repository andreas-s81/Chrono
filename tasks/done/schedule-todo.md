# Tasks: schedule

Each task: tests first, `make check-fast` green after edits, unit tests green when done. "SC n" = spec success criterion n.
Test one task with `swift test --package-path Packages/ChronoKit --filter '<filter>'`.
**Commits are waiting for the UI tests** (screen locked, see `decisions-autonomous.md` D10).

- [x] **T0 Constraint and entitlement commit.** `CONSTRAINTS.md` B8 exception (owner, expiry ≤ 90 days), `check-boundaries.sh`
      skips that one file for `URLSession`, `com.apple.security.network.client` entitlement. (committed `702c79c`) (SC 10)
- [x] **T1 Model and validation** (`ChronoCore/Schedule`). Filter: `ScheduleSettingsTests|ScheduleEditingTests`
- [x] **T2 Pure rules.** SC 3, SC 4, SC 6, SC 8. Filter: `ScheduleRules`
- [x] **T3 Stores:** `TargetOverrideStore`, `HolidayStore`, `observeValue`, migration `"v4"`. SC 11.
      Filter: `StoreContractTests|MigrationV4`
- [x] **T4 Services:** `HolidaySync`, `DailyTargetService`. Filter: `HolidaySyncTests|DailyTargetServiceTests`
- [x] **T5 `NagerHolidayClient`** with recorded fixtures and a `URLProtocol` stub. Filter: `NagerHolidayClientTests`
- [x] **T6 Screen:** view model and the Workweek, Automation and Capacity cards. Filter: `ScheduleScreenViewModelTests`
      (wiring into the app is done with T9)
- [x] **T7 Holidays card.** SC 9. Filter: `HolidaysViewModelTests`
- [x] **T8 Sidebar footer** `FocusTargetCard`. SC 5. Filter: `FocusTargetViewModelTests`
- [x] **T8b `timer-core` fix** (own commit): idle operations take the return time (D9). Done and snapshot
      `refs/snapshots/timer-late-answer`; commit when the UI tests can run. Filter: `TimerIdle|TimerServicePause`
- [x] **T9 Automation and wiring:** `ReminderCenter` and `IdleSource` adapters, `ScheduleAutomation`, idle alert, app wiring.
      SC 6, SC 7, SC 12. Filter: `ScheduleAutomationTests|IdlePromptViewModelTests`
- [x] **T10 Close-out:** rendering tests, UI smoke flow with audit, performance (SC 12), `codesign -d --entitlements -`
      on the Debug build (SC 10), `SPEC-persistence.md`, `SPEC-schedule.md` implementation notes, capability map,
      `CONSTRAINTS.md` numbers, archive. SC 13; `make check-full` green.

## Still open (needs an unlocked screen)

- [ ] `make check-full` green, including the new `ScheduleFlowTests` (written and compiled, never run) (SC 2, SC 13).
- [ ] Commit in order: the `timer-core` fix, the schedule module, the constraints numbers.
