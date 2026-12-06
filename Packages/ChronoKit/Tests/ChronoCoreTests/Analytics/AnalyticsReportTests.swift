import ChronoCore
import Foundation
import Testing

@Suite("AnalyticsReport figures (spec analytics D0, D3, D4, D6, D9)")
struct AnalyticsReportTests {
    private func report(_ aggregates: AnalyticsAggregates, at now: Date = dec(9, 15), session: ActiveSession? = nil)
        -> AnalyticsReport
    {
        aggregates.report(session: session, at: now, calendar: mondayFirst)
    }

    @Test("Total, average and goal count days with a target from the first entry on; today counts for the average")
    func averages() {
        let result = report(aggregates([workday(7, hours: 8), workday(8, hours: 4), workday(9, hours: 3)]))

        #expect(result.total == .hours(15))
        // 3 and 4 December are before the first entry; the weekend has no target.
        #expect(result.average == .hours(5))
        #expect(result.goal == .hours(8))
        #expect(result.days.count == 7)
        #expect(result.days.first?.day == decDay(3))
        #expect(result.days.last?.logged == .hours(3))
        #expect(result.days.last?.reachedTarget == false)
    }

    @Test("Consistency and compliance leave today out until it has reached its target")
    func consistency() {
        let early = report(aggregates([workday(7, hours: 8), workday(8, hours: 4), workday(9, hours: 3)]))
        #expect(early.consistency == 75)
        #expect(early.consistencyWord == .building)
        #expect(early.compliance == AnalyticsReport.Compliance(met: 1, of: 2))

        let reached = report(aggregates([workday(7, hours: 8), workday(8, hours: 4), workday(9, hours: 8)]))
        #expect(reached.consistency == 83)
        #expect(reached.consistencyWord == .consistent)
        #expect(reached.compliance == AnalyticsReport.Compliance(met: 2, of: 3))

        let low = report(aggregates([workday(7, hours: 1), workday(8, hours: 2)]))
        #expect(low.consistency == 19)
        #expect(low.consistencyWord == .irregular)
    }

    @Test(
        "A marked day of any kind is a day off: no missed day, no lower average, consistency or streak (spec analytics D18)"
    )
    func daysOff() {
        // Monday the 7th and Wednesday the 9th worked a full day; Tuesday the 8th was marked and kept its 8 h target.
        let entries = [workday(7, hours: 8), workday(9, hours: 8)]
        let unmarked = report(aggregates(entries))
        #expect(unmarked.average == .hours(8) * 2 / 3)
        #expect(unmarked.compliance == AnalyticsReport.Compliance(met: 2, of: 3))
        #expect(unmarked.streak.days == 1, "the missed Tuesday ends the streak")

        // The caller marks the day whatever its kind: the target is zeroed here, so a kept target doesn't count.
        let marked = report(aggregates(entries, daysOff: [decDay(8)]))
        #expect(marked.average == .hours(8))
        #expect(marked.compliance == AnalyticsReport.Compliance(met: 2, of: 2))
        #expect(marked.consistency == 100)
        #expect(marked.streak.days == 2, "the marked day is skipped, not counted and not breaking")
        #expect(marked.days.first { $0.day == decDay(8) }?.target == .zero)
    }

    @Test("Nothing tracked leaves every figure empty")
    func empty() {
        let result = report(aggregates([]))

        #expect(result.isEmpty)
        #expect(result.average == nil && result.goal == nil)
        #expect(result.consistency == nil && result.consistencyWord == nil && result.compliance == nil)
        #expect(result.peak == nil && result.categories.isEmpty)
        #expect(result.streak == AnalyticsReport.Streak(days: 0, reachedLimit: false))
        #expect(result.change == nil)
    }

    @Test("The change compares with the previous period up to the same moment, and is absent without one")
    func change() {
        let morning = timelineEntry("then", dec(2, 9), dec(2, 12))
        let afternoon = timelineEntry("later", dec(2, 14), dec(2, 16))
        let data = aggregates(
            [workday(8, hours: 22)], previousWholeTotal: .hours(10), previousLastDay: [morning, afternoon])

        // By 10:00 only the first hour of the morning entry had been tracked: 10 h + 1 h.
        #expect(abs((report(data, at: dec(9, 10)).change ?? 0) - 1) < 0.000_001)
        // By 17:00 both had: 10 h + 3 h + 2 h.
        #expect(abs((report(data, at: dec(9, 17)).change ?? 0) - (22.0 / 15 - 1)) < 0.000_001)
        #expect(report(aggregates([workday(8, hours: 2)])).change == nil)
    }

    @Test("An entry from the evening before the previous period's last day is not counted twice")
    func crossingMidnight() {
        let crossing = timelineEntry("late", dec(1, 23), dec(2, 1))
        let own = timelineEntry("own", dec(2, 9), dec(2, 10))
        let data = aggregates(
            [workday(8, hours: 8)], previousWholeTotal: .hours(5), previousLastDay: [crossing, own])

        // 5 h of whole days (which already hold the late entry) and 1 h of the last day: 8 / 6 − 1.
        #expect(abs((report(data, at: dec(9, 15)).change ?? 0) - (8.0 / 6 - 1)) < 0.000_001)
    }

    @Test("The running session counts as if it were stopped now, paused or running")
    func session() {
        let running = ActiveSession(title: "now", firstStartedAt: dec(9, 9))
        #expect(report(aggregates([]), at: dec(9, 11), session: running).total == .hours(2))
        let paused = TimerRules.pause(running, at: dec(9, 10))
        #expect(report(aggregates([]), at: dec(9, 11), session: paused).total == .hours(1))
    }

    @Test("A session read later equals a report that treats it as an entry ending then")
    func sessionEquivalence() {
        let tag = Tag(name: "a", colorHex: "#ff6b35", sortOrder: 0)
        let entries = [workday(7, hours: 8, tags: [tag.id]), workday(8, hours: 4), workday(9, hours: 2, from: 7)]
        let pause = Pause(startedAt: dec(9, 10), endedAt: dec(9, 10, 30))
        var long = ActiveSession(title: "long", firstStartedAt: dec(9, 22), tagIDs: [tag.id])
        long.pauses = []
        let sessions = [
            ActiveSession(title: "morning", firstStartedAt: dec(9, 9), pauses: [pause], tagIDs: [tag.id]),
            ActiveSession(title: "tail", firstStartedAt: dec(9, 12), pausedSince: dec(9, 13)),
            long,
        ]
        let moments = [dec(9, 9, 30), dec(9, 11), dec(9, 17), dec(10, 0, 5), dec(10, 0, 30)]
        let finished = aggregates(
            entries, previousWholeTotal: .hours(9), previousLastDay: [workday(2, hours: 3)], tagOrder: [tag.id])

        for session in sessions {
            for now in moments where now >= session.firstStartedAt {
                let scratch = aggregates(
                    entries + [TimeEntry.snapshot(of: session, at: now)], previousWholeTotal: .hours(9),
                    previousLastDay: [workday(2, hours: 3)], tagOrder: [tag.id])
                let expected = report(scratch, at: now)
                let actual = report(finished, at: now, session: session)
                #expect(actual == expected)
            }
        }
    }
}
