import ChronoCore
import Foundation
import Testing

@Suite("Schedule rules: targets, holidays and capacity")
struct ScheduleTargetRulesTests {
    private let weekdays: [Weekday] = [.monday, .tuesday, .wednesday, .thursday, .friday]

    @Test(
        "The even split adds up exactly (criterion 3)",
        arguments: [(40 * 60, 5), (2_250, 5), (40 * 60, 3), (2_250, 7)])
    func evenSplit(minutes: Int, count: Int) {
        let days = Array(Weekday.ordered(firstWeekday: 2).prefix(count))
        let split = WorkweekRules.evenSplit(of: .minutes(minutes), over: days)

        #expect(split.values.reduce(.zero, +) == .minutes(minutes))
        let values = days.compactMap { split[$0] }
        #expect(values == values.sorted(by: >))
        #expect(WorkweekRules.evenSplit(of: .hours(1), over: []).isEmpty)
    }

    @Test("Inactive days have no target")
    func dailyTargets() {
        let targets = WorkweekRules.dailyTargets(of: settings(), firstWeekday: 2)
        #expect(targets[.monday] == .hours(8))
        #expect(targets[.saturday] == .zero)
        let flexible = settings {
            $0.activeDays = [.monday]
            $0.weeklyTarget = .hours(3)
            $0.distribution = .flexible([.monday: .hours(3)])
        }
        #expect(WorkweekRules.dailyTargets(of: flexible, firstWeekday: 2)[.monday] == .hours(3))
    }

    @Test("Nationwide holidays apply everywhere, regional ones only to their region (D15)")
    func holidayRules() {
        let national = holiday(day(1, 1), "New Year")
        let epiphany = holiday(day(1, 6), "Epiphany", regions: ["DE-BW", "DE-BY", "DE-ST"])
        let all = [epiphany, national]

        let bavaria = HolidayRegion(countryCode: "DE", subdivisionCode: "DE-BY")
        #expect(HolidayRules.applicable(all, in: bavaria) == [national, epiphany])
        #expect(
            HolidayRules.applicable(all, in: HolidayRegion(countryCode: "DE", subdivisionCode: "DE-BE")) == [national])
        #expect(HolidayRules.applicable(all, in: HolidayRegion(countryCode: "DE")) == [national])
        #expect(HolidayRules.subdivisions(in: all) == ["DE-BW", "DE-BY", "DE-ST"])
    }

    @Test("Override beats holiday beats weekday (criterion 4)")
    func precedence() {
        let wednesday = day(12, 9)
        let saturday = day(12, 12)
        let adjusting = settings { $0.holidays.adjustsQuota = true }
        func target(_ key: DayKey, _ value: ScheduleSettings, _ adjustments: TargetAdjustments) -> Duration {
            DailyTarget.target(on: key, settings: value, adjustments: adjustments, firstWeekday: 2)
        }
        func week(_ value: ScheduleSettings, _ adjustments: TargetAdjustments) -> Duration {
            DailyTarget.weeklyTarget(
                containing: monday(12), settings: value, adjustments: adjustments, calendar: berlin)
        }
        let onWednesday = TargetAdjustments(holidays: [wednesday])

        #expect(target(wednesday, adjusting, onWednesday) == .zero)
        #expect(week(adjusting, onWednesday) == .hours(32))
        #expect(target(wednesday, settings(), onWednesday) == .hours(8))
        #expect(week(settings(), onWednesday) == .hours(40))
        let overridden = TargetAdjustments(holidays: [wednesday], overrides: [wednesday: .hours(6)])
        #expect(target(wednesday, adjusting, overridden) == .hours(6))
        #expect(week(adjusting, overridden) == .hours(38))
        #expect(week(adjusting, TargetAdjustments(holidays: [saturday])) == .hours(40))
    }

    @Test("A week with a daylight-saving change still has seven days")
    func dstWeek() {
        let march = berlin.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 12)) ?? .distantPast
        let week = DailyTarget.week(containing: march, calendar: berlin)
        #expect(week.count == 7)
        #expect(week.first == day(3, 23))
        #expect(week.last == day(3, 29))
    }

    @Test("Capacity tiles show the design's values (criterion 1)")
    func capacityDefaults() {
        let summary = CapacitySummary.make(settings: settings(), holidays: [], today: day(12, 5), calendar: berlin)

        #expect(summary.weeklyTarget == .hours(40))
        #expect(summary.activeDayCount == 5)
        #expect(summary.dailyPace == .hours(8))
        #expect(summary.isEven)
        #expect(summary.nextHoliday == nil)
        #expect(summary.nextHolidayWeek == nil)
        #expect(summary.dailyRest == .minutes(80))
    }

    @Test(
        "Daily rest counts whole work-and-rest cycles (D8)", arguments: BreakRhythm.allCases.filter { $0 != .off })
    func dailyRest(rhythm: BreakRhythm) {
        let value = settings { $0.automation.rhythm = rhythm }
        let summary = CapacitySummary.make(settings: value, holidays: [], today: day(12, 5), calendar: berlin)
        // 8 h hold 8 cycles of 60 min, 16 of 30 min or 4 of 110 min: 80 min of rest each way.
        #expect(summary.dailyRest == .minutes(80))
    }

    @Test("With break reminders off there is no daily rest (D7, D8)")
    func dailyRestOff() {
        let value = settings { $0.automation.rhythm = .off }
        let summary = CapacitySummary.make(settings: value, holidays: [], today: day(12, 5), calendar: berlin)
        #expect(summary.dailyRest == .zero)
    }

    @Test("Upcoming days are the next holidays on working days, with the hours they remove")
    func upcoming() {
        let holidays = [
            holiday(day(12, 26), "Saturday holiday"), holiday(day(12, 25), "Christmas"),
            holiday(day(12, 25), "Same day"), holiday(day(1, 1, year: 2027), "New Year"), holiday(day(1, 2), "Past"),
        ]
        let adjusting = settings { $0.holidays.adjustsQuota = true }
        let next = UpcomingHolidays.next(
            3, from: day(12, 5), holidays: holidays, settings: adjusting, firstWeekday: 2)

        #expect(next.map(\.holiday.day) == [day(12, 25), day(1, 1, year: 2027)])
        #expect(next.allSatisfy { $0.removed == .hours(8) })
        let plain = UpcomingHolidays.next(
            1, from: day(12, 5), holidays: holidays, settings: settings(), firstWeekday: 2)
        #expect(plain.first?.removed == .zero)
        let summary = CapacitySummary.make(settings: adjusting, holidays: holidays, today: day(12, 5), calendar: berlin)
        #expect(summary.nextHoliday?.holiday.day == day(12, 25))
        #expect(summary.nextHolidayWeek == 52)
    }

    @Test("Logged today counts what starts today, plus a session that started today (D21)")
    func loggedTime() {
        let early = TimeEntry(
            title: "", startedAt: monday(8), endedAt: monday(14, 10), activeDuration: .minutes(370))
        let overnight = TimeEntry(
            title: "", startedAt: monday(-1), endedAt: monday(1), activeDuration: .hours(2))
        let session = ActiveSession(title: "", firstStartedAt: monday(14, 30))

        let total = LoggedTime.today(
            entries: [early, overnight], session: session, at: monday(15), calendar: berlin)
        #expect(total == .minutes(400))
        let old = ActiveSession(title: "", firstStartedAt: monday(-2))
        #expect(LoggedTime.today(entries: [], session: old, at: monday(1), calendar: berlin) == .zero)
        #expect(LoggedTime.today(entries: [early], session: nil, at: monday(15), calendar: berlin) == .minutes(370))
    }
}

@Suite("Schedule rules: lunch, reminders, idle and refresh")
struct ScheduleAutomationRulesTests {
    private func session(_ pauses: [Pause] = [], pausedSince: Date? = nil) -> ActiveSession {
        ActiveSession(title: "", firstStartedAt: monday(9), pauses: pauses, pausedSince: pausedSince)
    }

    private func pause(_ from: Date, _ minutes: Int) -> Pause {
        Pause(startedAt: from, endedAt: from.addingTimeInterval(Double(minutes) * 60))
    }

    @Test("Lunch is proposed after a long stretch without a long enough break (criterion 8)")
    func lunch() {
        let rule = ScheduleDefaults.settings.automation.lunch
        #expect(rule.proposedDeduction(for: session(), at: monday(15)) == .minutes(45))
        #expect(rule.proposedDeduction(for: session([pause(monday(12), 50)]), at: monday(16)) == nil)
        #expect(rule.proposedDeduction(for: session([pause(monday(12), 30)]), at: monday(15)) == .minutes(45))
        #expect(rule.proposedDeduction(for: session(), at: monday(13, 50)) == nil)
        #expect(rule.proposedDeduction(for: session(pausedSince: monday(15)), at: monday(16)) == nil)
        var off = rule
        off.isEnabled = false
        #expect(off.proposedDeduction(for: session(), at: monday(15)) == nil, "the lunch switch is off")
    }

    @Test("One lunch decision: none, ask or deduct, from both switches and the mode (D6, D34)")
    func lunchDecision() {
        var automation = ScheduleDefaults.settings.automation
        func decision(_ session: ActiveSession, at now: Date) -> LunchDecision {
            automation.lunchDecision(for: session, at: now, calendar: berlin)
        }
        let noon = DateInterval(start: monday(12), end: monday(12, 45))
        #expect(automation.lunchApplies)
        guard case .ask(let asked) = decision(session(), at: monday(15)) else {
            Issue.record("no question")
            return
        }
        #expect(DateInterval(start: asked.startedAt, end: asked.endedAt) == noon)
        #expect(decision(session(), at: monday(13, 50)) == .none, "below the threshold")
        automation.lunch.mode = .automatic
        guard case .deduct(let deducted) = decision(session(), at: monday(15)) else {
            Issue.record("asked")
            return
        }
        #expect(DateInterval(start: deducted.startedAt, end: deducted.endedAt) == noon)
        #expect(decision(session([pause(monday(12), 50)]), at: monday(16)) == .none)
        automation.lunch.isEnabled = false
        #expect(!automation.lunchApplies)
        #expect(decision(session(), at: monday(15)) == .none, "the lunch switch is off")
        automation.lunch.isEnabled = true
        automation.isEnabled = false
        #expect(!automation.lunchApplies)
        #expect(decision(session(), at: monday(15)) == .none, "automation is off")
    }

    @Test("The deducted break starts at the lunch start, moved inside the session when it lies outside (D9)")
    func lunchPlacement() {
        let rule = ScheduleDefaults.settings.automation.lunch
        func placed(from start: Date, at now: Date) -> DateInterval {
            let session = ActiveSession(title: "", firstStartedAt: start)
            let pause = rule.pause(lasting: .minutes(45), in: session, at: now, calendar: berlin)
            return DateInterval(start: pause.startedAt, end: pause.endedAt)
        }
        #expect(placed(from: monday(9), at: monday(15)) == DateInterval(start: monday(12), end: monday(12, 45)))
        #expect(placed(from: monday(13), at: monday(19)) == DateInterval(start: monday(13), end: monday(13, 45)))
        #expect(placed(from: monday(6), at: monday(12, 30)) == DateInterval(start: monday(11, 45), end: monday(12, 30)))
    }

    @Test("Reminders follow the start, then every work stretch up to twelve hours (criterion 6)")
    func reminders() {
        let plan = ReminderPlanner.plan(session: session(), settings: settings(), now: monday(9))
        #expect(plan.first?.fireAt == monday(9, 50))
        #expect(plan.dropFirst().first?.fireAt == monday(10, 40))
        #expect(plan.last.map { $0.fireAt <= monday(21) } == true)
        #expect(plan.count == 14)
        #expect(Set(plan.map(\.id)).count == plan.count)
    }

    @Test("A reminder exactly twelve hours ahead is still planned")
    func reminderAtHorizon() {
        // From 09:30 the stretches end at 09:50, 10:40, … and the fifteenth at 21:30, exactly twelve hours on.
        let plan = ReminderPlanner.plan(session: session(), settings: settings(), now: monday(9, 30))
        #expect(plan.last?.fireAt == monday(21, 30))
    }

    @Test("A resume restarts the count; later plans skip what already fired")
    func remindersAfterResume() {
        let resumed = session([pause(monday(9, 30), 10)])
        let plan = ReminderPlanner.plan(session: resumed, settings: settings(), now: monday(9, 40))
        #expect(plan.first?.fireAt == monday(10, 30))
        let later = ReminderPlanner.plan(session: session(), settings: settings(), now: monday(10))
        #expect(later.first?.fireAt == monday(10, 40))
    }

    @Test("No reminders while paused, without a session, with automation off or with the rhythm Off (D7)")
    func noReminders() {
        #expect(
            ReminderPlanner.plan(session: session(pausedSince: monday(10)), settings: settings(), now: monday(10))
                .isEmpty)
        #expect(ReminderPlanner.plan(session: nil, settings: settings(), now: monday(10)).isEmpty)
        let off = settings { $0.automation.isEnabled = false }
        #expect(ReminderPlanner.plan(session: session(), settings: off, now: monday(10)).isEmpty)
        let noBreaks = settings { $0.automation.rhythm = .off }
        #expect(ReminderPlanner.plan(session: session(), settings: noBreaks, now: monday(10)).isEmpty)
    }

    @Test("Idle starts at the last input or when sleep began, and two periods merge (D10, D11)")
    func idle() {
        #expect(IdleRules.idleStart(lastInput: monday(11), sleepStart: nil) == monday(11))
        #expect(IdleRules.idleStart(lastInput: monday(12, 1), sleepStart: monday(12)) == monday(12))
        #expect(IdleRules.shouldPrompt(idle: .minutes(5), threshold: .five))
        #expect(!IdleRules.shouldPrompt(idle: .minutes(4), threshold: .five))
        let first = IdlePeriod(start: monday(11), end: monday(11, 30))
        let second = IdlePeriod(start: monday(11, 45), end: monday(12))
        #expect(IdleRules.merge(first, second) == IdlePeriod(start: monday(11), end: monday(12)))
        #expect(IdleRules.merge(nil, second) == second)
        #expect(first.duration == .minutes(30))
    }

    @Test("The daily check fetches what is missing, once a day, only with a region (D17 d)")
    func refresh() {
        let region = HolidayRegion(countryCode: "DE")
        let today = day(12, 5)
        func years(_ cached: Set<Int>, last: DayKey? = nil, region: HolidayRegion?) -> [Int] {
            HolidayRefreshRules.yearsToFetch(region: region, cachedYears: cached, lastAttempt: last, today: today)
        }
        #expect(years([2026], region: region) == [2027])
        #expect(years([], region: region) == [2026, 2027])
        #expect(years([2026, 2027], region: region) == [])
        #expect(years([], last: today, region: region) == [])
        #expect(years([], last: day(12, 4), region: region) == [2026, 2027])
        #expect(years([], region: nil) == [])
    }
}
