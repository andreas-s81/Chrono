import ChronoCore
import Foundation
import Testing

private let window = CoreWindow(start: TimeOfDay(hour: 9), end: TimeOfDay(hour: 17, minute: 30))
private let workday = DayStatus(target: .hours(8))

/// A morning on Monday 2026-12-07 in Berlin that should nudge; each test changes one thing.
private func morning(_ change: (inout MorningNudgeState) -> Void = { _ in }) -> MorningNudgeState {
    var state = MorningNudgeState(
        now: monday(8, 30), today: workday, hasSession: false, loggedToday: false, lastNudged: day(12, 6),
        window: window, isEnabled: true)
    change(&state)
    return state
}

@Suite("Morning nudge rules (spec automation D2)")
struct MorningNudgeRulesTests {
    @Test("An unlock on a workday morning with nothing tracked nudges")
    func nudges() {
        #expect(MorningNudgeRules.shouldNudge(morning(), calendar: berlin))
    }

    @Test(
        "Each condition alone stops the nudge",
        arguments: [
            "switch off", "session", "logged", "already today", "holiday", "vacation", "time off in lieu",
        ])
    func eachCondition(condition: String) {
        let state = morning { state in
            switch condition {
            case "switch off": state.isEnabled = false
            case "session": state.hasSession = true
            case "logged": state.loggedToday = true
            case "already today": state.lastNudged = day(12, 7)
            case "holiday": state.today = DayStatus(target: .zero, isPublicHoliday: true)
            case "vacation": state.today = DayStatus(target: .zero, kind: .vacation)
            default: state.today = DayStatus(target: .hours(8), kind: .timeOffInLieu)
            }
        }
        #expect(!MorningNudgeRules.shouldNudge(state, calendar: berlin))
    }

    @Test(
        "From an hour before the core window until it ends",
        arguments: [(7, 59, false), (8, 0, true), (17, 29, true), (17, 30, false)])
    func window(hour: Int, minute: Int, nudges: Bool) {
        let state = morning { $0.now = monday(hour, minute) }
        #expect(MorningNudgeRules.shouldNudge(state, calendar: berlin) == nudges)
    }

    @Test("A day with nothing on its target and no marker is off too")
    func noTarget() {
        #expect(!MorningNudgeRules.shouldNudge(morning { $0.today = DayStatus(target: .zero) }, calendar: berlin))
    }
}

@Suite("Evening nudge planner (spec automation D5)")
struct EveningNudgePlannerTests {
    private let started = TimerRules.start(SessionDraft(title: "Review"), at: monday(9))

    private func plan(
        _ session: ActiveSession?, at now: Date, enabled: Bool = true, dismissed: EveningDismissal? = nil
    ) -> PlannedNudge? {
        EveningNudgePlanner.plan(
            session: session, window: window, isEnabled: enabled, dismissed: dismissed, now: now, calendar: berlin)
    }

    @Test("A running session is nudged 30 min after the core window ends, with its active time then")
    func planned() throws {
        let nudge = try #require(plan(started, at: monday(10)))
        #expect(nudge.fireAt == monday(18))
        #expect(nudge.session == monday(9))
        #expect(nudge.title == "Review")
        #expect(nudge.activeAtFire == .hours(9))
    }

    @Test("Pauses come off the active time; a paused session gets none")
    func pauses() throws {
        let paused = TimerRules.pause(started, at: monday(12))
        #expect(plan(paused, at: monday(12, 30)) == nil)
        let resumed = TimerRules.resume(paused, at: monday(13))
        #expect(try #require(plan(resumed, at: monday(13))).activeAtFire == .hours(8))
    }

    @Test("None after the time has passed, after Keep Running, with the switch off, or without a session")
    func none() {
        #expect(plan(started, at: monday(18)) == nil)
        #expect(plan(started, at: monday(10), dismissed: EveningDismissal(session: monday(9), day: day(12, 7))) == nil)
        #expect(plan(started, at: monday(10), enabled: false) == nil)
        #expect(plan(nil, at: monday(10)) == nil)
    }

    @Test("Keep Running counts for one session on one day")
    func dismissalIsNarrow() {
        let otherSession = EveningDismissal(session: monday(8), day: day(12, 7))
        #expect(plan(started, at: monday(10), dismissed: otherSession) != nil)
        let yesterday = EveningDismissal(session: monday(9), day: day(12, 6))
        #expect(plan(started, at: monday(10), dismissed: yesterday) != nil)
    }

    @Test("A session running into the next day is nudged that evening")
    func nextDay() throws {
        let tuesday = try #require(berlin.date(byAdding: .day, value: 1, to: monday(10)))
        let tuesdayEvening = try #require(berlin.date(byAdding: .day, value: 1, to: monday(18)))
        #expect(try #require(plan(started, at: tuesday)).fireAt == tuesdayEvening)
    }

    @Test("On the day the clocks go forward, the nudge is at 18:00 local time, an hour less after 01:00")
    func daylightSaving() throws {
        let night = try #require(berlin.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 1)))
        let session = TimerRules.start(SessionDraft(title: "Sunday"), at: night)
        let nudge = try #require(plan(session, at: night))
        #expect(berlin.dateComponents([.hour, .minute], from: nudge.fireAt) == DateComponents(hour: 18, minute: 0))
        #expect(nudge.activeAtFire == .hours(16))
    }
}

@Suite("Nudge settings (spec automation D13)")
struct NudgeSettingsTests {
    @Test("Missing means both on; a stored value reads back; an unreadable one means both on and says so")
    func load() async throws {
        let store = InMemoryStores().stores.settings
        #expect(await NudgeSettings.load(from: store) == (NudgeSettings.defaults, false))
        try await store.setValue(NudgeSettings(morning: false, evening: true), for: .automationNudges)
        #expect(await NudgeSettings.load(from: store) == (NudgeSettings(morning: false, evening: true), false))
        try await store.setValue("broken", for: .automationNudges)
        #expect(await NudgeSettings.load(from: store) == (NudgeSettings.defaults, true))
    }
}
