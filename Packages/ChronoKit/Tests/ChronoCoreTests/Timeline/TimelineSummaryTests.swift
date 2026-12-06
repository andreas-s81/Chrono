import ChronoCore
import Foundation
import Testing

private let design = UUID()
private let code = UUID()
private let weekDays = (7...13).map(decDay)

/// Eight hours Monday to Friday of both weeks.
private let targets = Dictionary(
    uniqueKeysWithValues: (1...13).map {
        (decDay($0), [5, 6, 12, 13].contains($0) ? Duration.zero : Duration.hours(8))
    })

private func summary(_ entries: [TimeEntry], session: ActiveSession? = nil, at now: Date) -> WeekSummary {
    WeekSummary.make(
        week: weekDays, entries: entries, session: session, targets: targets, at: now, calendar: berlin)
}

@Suite("WeekSummary (spec timeline D1, D14–D16)")
struct WeekSummaryTests {
    @Test("Time counts on the day it starts, in full for each of its tags, the session included")
    func totals() {
        let entries = [
            timelineEntry("a", dec(7, 9), dec(7, 11), tags: [design, code]),
            timelineEntry("night", dec(8, 23), dec(9, 1), tags: [code]),
            timelineEntry("before", dec(6, 23), dec(7, 3)),
        ]
        let session = ActiveSession(title: "", firstStartedAt: dec(9, 9), tagIDs: [design])

        let week = summary(entries, session: session, at: dec(9, 10))

        #expect(week.logged == .hours(5))
        #expect(week.perDay[decDay(7)] == .hours(2))
        #expect(week.perDay[decDay(8)] == .hours(2))
        #expect(week.perDay[decDay(9)] == .hours(1))
        #expect(week.perTag == [design: .hours(3), code: .hours(4)])
        #expect(week.target == .hours(40))
        #expect(week.fraction == 0.125)
    }

    @Test("This week is compared with last week up to the same moment")
    func sameMoment() {
        let entries = [
            timelineEntry("this", dec(7, 9), dec(7, 12)),
            timelineEntry("last Monday", dec(1, 0), dec(1, 1)),
            timelineEntry("straddles", dec(2, 9), dec(2, 12)),
            timelineEntry("later last week", dec(4, 9), dec(4, 12)),
        ]
        // Wednesday 10:00; last week by Wednesday the 2nd 10:00 had one hour and one hour.
        #expect(summary(entries, at: dec(9, 10)).change == .hours(3) - .hours(2))
    }

    @Test("A finished week compares whole weeks; a week ahead, or after an empty one, compares nothing")
    func finishedAndFuture() {
        let entries = [
            timelineEntry("this", dec(7, 9), dec(7, 12)),
            timelineEntry("last", dec(4, 9), dec(4, 14)),
        ]
        #expect(summary(entries, at: dec(20, 10)).change == .hours(3) - .hours(5))
        #expect(summary(entries, at: dec(3, 10)).change == nil)
        #expect(summary([entries[0]], at: dec(20, 10)).change == nil)
    }

    @Test("The average counts days with a target that have begun")
    func average() {
        let entries = [
            timelineEntry("mon", dec(7, 9), dec(7, 15)),
            timelineEntry("tue", dec(8, 9), dec(8, 13)),
            timelineEntry("sat", dec(12, 9), dec(12, 11)),
        ]
        #expect(summary(entries, at: dec(8, 18)).average == .hours(5))
        #expect(summary(entries, at: dec(20, 18)).average == .hours(2))
        #expect(summary(entries, at: dec(3, 10)).average == nil)
        let dayOff = WeekSummary.make(
            week: weekDays, entries: entries, session: nil, targets: [:], at: dec(20, 0), calendar: berlin)
        #expect(dayOff.average == nil && dayOff.fraction == 0)
    }

    @Test(
        "The average skips marked days of every kind, including time off in lieu whose target is kept (spec analytics D18)"
    )
    func averageSkipsDaysOff() {
        let entries = [
            timelineEntry("mon", dec(7, 9), dec(7, 15)),
            timelineEntry("tue", dec(8, 9), dec(8, 13)),
        ]
        func average(daysOff: Set<DayKey>) -> Duration? {
            WeekSummary.make(
                week: weekDays, entries: entries, session: nil, targets: targets, daysOff: daysOff, at: dec(10, 18),
                calendar: berlin
            ).average
        }
        // Wednesday and Thursday have a target of 8 h and nothing logged: they pull the average down unless marked.
        #expect(average(daysOff: []) == .minutes(150))
        #expect(average(daysOff: [decDay(9)]) == .hours(10) / 3)
        #expect(average(daysOff: [decDay(9), decDay(10)]) == .hours(5))
        #expect(average(daysOff: Set(weekDays)) == nil)
    }
}

@Suite("MonthSummary (spec timeline D19)")
struct MonthSummaryTests {
    @Test("Each day has its time, target, whether it was reached, and up to three tags in sidebar order")
    func days() throws {
        let order = [UUID(), UUID(), UUID(), UUID()]
        let entries = [
            timelineEntry("a", dec(7, 8), dec(7, 12), tags: [order[3], order[1]]),
            timelineEntry("b", dec(7, 13), dec(7, 17), tags: [order[2], order[0]]),
            timelineEntry("c", dec(8, 9), dec(8, 10)),
        ]

        let month = MonthSummary.days(
            [decDay(7), decDay(8), decDay(12)],
            input: MonthSummary.Input(entries: entries, session: nil, targets: targets, tagOrder: order),
            at: dec(9, 0), calendar: berlin)

        let monday = try #require(month.first)
        #expect(monday.logged == .hours(8))
        #expect(monday.reachedTarget)
        #expect(monday.tagIDs == [order[0], order[1], order[2]])
        #expect(!month[1].reachedTarget)
        #expect(month[2].target == .zero && !month[2].reachedTarget)
    }

    @Test("A marked day carries its kind and never shows the target-reached mark (spec schedule D30)")
    func daysOff() {
        let entries = [timelineEntry("extra", dec(7, 8), dec(7, 17))]
        let month = MonthSummary.days(
            [decDay(7), decDay(8)],
            input: MonthSummary.Input(
                entries: entries, session: nil, targets: targets,
                daysOff: [decDay(7): .timeOffInLieu, decDay(8): .vacation], tagOrder: []),
            at: dec(9, 0), calendar: berlin)

        #expect(month.map(\.dayOff) == [.timeOffInLieu, .vacation])
        #expect(month[0].logged >= month[0].target && !month[0].reachedTarget)
    }

    @Test("The grid starts blank up to the first day's column")
    func blanks() {
        var monday = berlin
        monday.firstWeekday = 2
        // 1 December 2026 is a Tuesday.
        #expect(MonthSummary.leadingBlanks(before: decDay(1), calendar: monday) == 1)
        var sunday = berlin
        sunday.firstWeekday = 1
        #expect(MonthSummary.leadingBlanks(before: decDay(1), calendar: sunday) == 2)
    }
}
