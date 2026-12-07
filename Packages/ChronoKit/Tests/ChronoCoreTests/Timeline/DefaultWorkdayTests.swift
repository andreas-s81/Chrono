import ChronoCore
import Foundation
import Testing

/// Spec timeline D17 and criteria 1–7. 2026-12-07 is a Monday; the window is 09:00–17:30, lunch 12:00–12:45.
@Suite("DefaultWorkday rules (spec timeline D17)")
struct DefaultWorkdayTests {
    private let workday = DayStatus(target: .hours(8))

    private func plan(
        on day: DayKey = decDay(4), status: DayStatus? = nil, settings: ScheduleSettings = settings(),
        entries: [TimeEntry] = [], session: ActiveSession? = nil, at now: Date = dec(7, 12)
    ) -> Result<DefaultWorkday.Plan, DefaultWorkday.Refusal> {
        DefaultWorkday.plan(
            on: day,
            context: DefaultWorkday.Context(
                status: status ?? workday, settings: settings, entries: entries, session: session),
            at: now, calendar: berlin)
    }

    @Test("A past workday with the defaults is 09:00–17:30 with lunch 12:00–12:45, 7h 45m active")
    func standard() throws {
        let result = try plan().get()

        #expect(result.span == DateInterval(start: dec(4, 9), end: dec(4, 17, 30)))
        let pause = try #require(result.pause)
        #expect(pause.startedAt == dec(4, 12) && pause.endedAt == dec(4, 12, 45) && pause.kind == .manual)
        #expect(result.activeDuration == .minutes(7 * 60 + 45))
    }

    @Test("The configured window, lunch length and lunch start are used")
    func configured() throws {
        let custom = settings {
            $0.coreWindow = CoreWindow(start: TimeOfDay(hour: 8, minute: 30), end: TimeOfDay(hour: 16))
            $0.automation.lunch = LunchRule(
                deduction: .minutes(30), threshold: .hours(5), start: TimeOfDay(hour: 12, minute: 30))
        }
        let result = try plan(settings: custom).get()
        #expect(result.span == DateInterval(start: dec(4, 8, 30), end: dec(4, 16)))
        #expect(result.pause?.startedAt == dec(4, 12, 30) && result.pause?.endedAt == dec(4, 13))
        #expect(result.activeDuration == .minutes(7 * 60))
    }

    @Test("With automation or the lunch switch off there is no pause")
    func automationOff() throws {
        for value in [settings { $0.automation.isEnabled = false }, settings { $0.automation.lunch.isEnabled = false }]
        {
            let result = try plan(settings: value).get()
            #expect(result.pause == nil)
            #expect(result.activeDuration == .minutes(8 * 60 + 30))
        }
    }

    @Test("Only into free time: an entry inside the span refuses, one that touches it doesn't")
    func freeTime() throws {
        let inside = timelineEntry("x", dec(4, 10), dec(4, 11))
        #expect(plan(entries: [inside]) == .failure(.hasEntries))
        let before = timelineEntry("x", dec(4, 8), dec(4, 9))
        let after = timelineEntry("x", dec(4, 17, 30), dec(4, 18))
        _ = try plan(entries: [before, after]).get()
        let crossing = timelineEntry("x", dec(4, 8, 30), dec(4, 9, 1))
        #expect(plan(entries: [crossing]) == .failure(.hasEntries))
    }

    @Test("Days with nothing to log: the future, weekends and holidays, and every kind of day off")
    func refusals() {
        #expect(plan(on: decDay(8), at: dec(7, 12)) == .failure(.future))
        #expect(plan(status: DayStatus(target: .zero)) == .failure(.noTarget))
        for kind in DayOffKind.allCases {
            #expect(
                plan(status: DayStatus(target: kind.zeroesTarget ? .zero : .hours(8), kind: kind))
                    == .failure(.dayOff(kind)))
        }
    }

    @Test("Today ends at now rounded down to 5 minutes, and the pause only counts if it fits")
    func today() throws {
        let morning = try plan(on: decDay(7), at: dec(7, 10, 32)).get()
        #expect(morning.span == DateInterval(start: dec(7, 9), end: dec(7, 10, 30)))
        #expect(morning.pause == nil)

        let afternoon = try plan(on: decDay(7), at: dec(7, 15, 3)).get()
        #expect(afternoon.span.end == dec(7, 15))
        #expect(afternoon.pause != nil)

        let evening = try plan(on: decDay(7), at: dec(7, 21)).get()
        #expect(evening.span.end == dec(7, 17, 30))

        #expect(plan(on: decDay(7), at: dec(7, 9, 0)) == .failure(.tooEarly))
        #expect(plan(on: decDay(7), at: dec(7, 8)) == .failure(.tooEarly))
    }

    @Test("A running session over the span refuses; one on another day, or after the span, doesn't")
    func runningSession() throws {
        let sinceMorning = ActiveSession(title: "", firstStartedAt: dec(7, 8))
        #expect(plan(on: decDay(7), session: sinceMorning, at: dec(7, 15)) == .failure(.timerRunning))
        _ = try plan(on: decDay(4), session: sinceMorning, at: dec(7, 15)).get()
        let later = ActiveSession(title: "", firstStartedAt: dec(7, 15, 30))
        #expect(plan(on: decDay(7), session: later, at: dec(7, 16)) == .failure(.timerRunning))
        // The span ends at 15:00 (now 15:03 rounded down); a session that began at 15:01 starts after it.
        let after = ActiveSession(title: "", firstStartedAt: dec(7, 15, 1))
        _ = try plan(on: decDay(7), session: after, at: dec(7, 15, 3)).get()
    }

    @Test("On the night the clocks go back the span is wall-clock time, so a window across 03:00 is an hour longer")
    func daylightSaving() throws {
        // Sunday 2026-10-25 ends daylight saving time in Berlin at 03:00; 01:00 to 08:00 is eight real hours.
        let night = settings {
            $0.coreWindow = CoreWindow(start: TimeOfDay(hour: 1), end: TimeOfDay(hour: 8))
            $0.automation.lunch = LunchRule(deduction: .minutes(45), threshold: .hours(5), start: TimeOfDay(hour: 5))
        }
        let result = try plan(on: DayKey(year: 2026, month: 10, day: 25), settings: night, at: dec(7, 12)).get()
        #expect(berlin.component(.hour, from: result.span.start) == 1)
        #expect(berlin.component(.hour, from: result.span.end) == 8)
        #expect(berlin.component(.hour, from: try #require(result.pause).startedAt) == 5)
        #expect(result.activeDuration == .minutes(8 * 60 - 45))
    }
}

@Suite("ManualEntry with a session running (spec tracker D15a)")
struct ManualEntryRunningSessionTests {
    private func span(sessionStart: Date?, now: Date) -> (Date, Date) {
        ManualEntry.defaultSpan(at: now, beforeSessionStarting: sessionStart, calendar: berlin)
    }

    @Test("With a session since 14:00 and the clock at 14:40, the default is 13:30–14:00")
    func beforeSession() {
        let result = span(sessionStart: dec(7, 14), now: dec(7, 14, 40))
        #expect(result.0 == dec(7, 13, 30) && result.1 == dec(7, 14))
        let rounded = span(sessionStart: dec(7, 14, 7), now: dec(7, 14, 40))
        #expect(rounded.1 == dec(7, 14, 5), "the session's start is rounded down to 5 minutes")
    }

    @Test("Without room before the session, or from an earlier day, it is the usual default")
    func noRoom() {
        let usual = ManualEntry.defaultSpan(at: dec(7, 14, 40), calendar: berlin)
        let early = span(sessionStart: dec(7, 0, 2), now: dec(7, 14, 40))
        #expect(early.0 == usual.start && early.1 == usual.end)
        let yesterday = span(sessionStart: dec(6, 22), now: dec(7, 14, 40))
        #expect(yesterday.0 == usual.start && yesterday.1 == usual.end)
        let none = span(sessionStart: nil, now: dec(7, 14, 40))
        #expect(none.0 == usual.start && none.1 == usual.end)
    }

    @Test("An entry runs over a session from its start until now, and not before or after")
    func runsOver() {
        let session = ActiveSession(title: "", firstStartedAt: dec(7, 14))
        let now = dec(7, 15)
        #expect(ManualEntry.runsOver(session, startedAt: dec(7, 13), endedAt: dec(7, 14, 1), at: now))
        #expect(ManualEntry.runsOver(session, startedAt: dec(7, 14, 30), endedAt: dec(7, 14, 45), at: now))
        #expect(!ManualEntry.runsOver(session, startedAt: dec(7, 13), endedAt: dec(7, 14), at: now))
        #expect(!ManualEntry.runsOver(session, startedAt: dec(7, 15), endedAt: dec(7, 16), at: now))
        #expect(!ManualEntry.runsOver(nil, startedAt: dec(7, 14), endedAt: dec(7, 15), at: now))
        #expect(
            ManualEntry.problem(
                startedAt: dec(7, 13), endedAt: dec(7, 14, 30), pauses: [], at: now, runningSession: session)
                == .overRunningSession)
    }
}
