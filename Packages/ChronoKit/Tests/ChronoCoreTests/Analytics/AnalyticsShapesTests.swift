import ChronoCore
import Foundation
import Testing

@Suite("AnalyticsReport shapes (spec analytics D5, D8, D10, D11)")
struct AnalyticsShapesTests {
    private func report(_ aggregates: AnalyticsAggregates, calendar: Calendar = mondayFirst) -> AnalyticsReport {
        aggregates.report(session: nil, at: dec(9, 15), calendar: calendar)
    }

    private func tags(_ count: Int) -> [ChronoCore.Tag] {
        (0..<count).map { ChronoCore.Tag(name: "t\($0)", colorHex: "#ff6b35", sortOrder: $0) }
    }

    @Test("The peak window is the 2½ hours with the most time, the earliest on a tie, with its share")
    func peak() throws {
        let busy = report(aggregates([timelineEntry("a", dec(8, 9, 30), dec(8, 12)), workday(7, hours: 1, from: 15)]))
        let window = try #require(busy.peak)
        #expect(window.startMinute == 9 * 60 + 30 && window.endMinute == 12 * 60)
        #expect(abs(window.share - 2.5 / 3.5) < 0.000_001)
        #expect(window.daypart == .morning)

        let tie = report(
            aggregates([timelineEntry("a", dec(8, 9), dec(8, 10)), timelineEntry("b", dec(8, 14), dec(8, 15))]))
        // Windows starting from 07:30 on all hold the first hour; the earliest that starts on tracked time wins.
        #expect(tie.peak?.startMinute == 9 * 60)
        #expect(tie.peak?.endMinute == 11 * 60 + 30)
    }

    @Test("Pauses are not tracked time, and a window never wraps past midnight")
    func pausesAndMidnight() throws {
        let pause = Pause(startedAt: dec(8, 10), endedAt: dec(8, 11))
        let paused = report(aggregates([timelineEntry("a", dec(8, 9), dec(8, 12, 30), pauses: [pause])]))
        // 9:00–12:30 less 10:00–11:00 is 2½ h; the best window holds 1½ h of it, from 09:00 (a tie with 09:30).
        #expect(paused.peak?.startMinute == 9 * 60)
        #expect(abs((paused.peak?.share ?? 0) - 0.6) < 0.000_001)

        let night = report(aggregates([timelineEntry("late", dec(8, 23), dec(9, 1, 30))]))
        let window = try #require(night.peak)
        // 23:00–24:00 and 00:00–01:30 are on both ends of the day: the morning end holds more.
        #expect(window.startMinute == 0 && window.endMinute == 150)
        #expect(abs(window.share - 0.6) < 0.000_001)
    }

    @Test("The day part follows the window's start")
    func dayparts() throws {
        let afternoon = report(aggregates([timelineEntry("a", dec(8, 13), dec(8, 15))]))
        #expect(afternoon.peak?.daypart == .afternoon)
        let evening = report(aggregates([timelineEntry("a", dec(8, 18), dec(8, 20))]))
        #expect(evening.peak?.daypart == .evening)
    }

    @Test("Categories use the first tag in sidebar order, untagged apart, and the rows add up to 100")
    func categories() throws {
        let all = tags(3)
        let order = all.map(\.id)
        let data = aggregates(
            [
                workday(7, hours: 1, tags: [all[1].id, all[0].id]), workday(8, hours: 1, tags: [all[1].id]),
                workday(9, hours: 1), workday(8, hours: 1, from: 12, tags: [all[2].id]),
            ], tagOrder: order)
        let rows = report(data).categories

        #expect(rows.map(\.kind) == [.tag(all[0].id), .tag(all[1].id), .tag(all[2].id), .noTag])
        #expect(rows.map(\.percent) == [25, 25, 25, 25])
        #expect(rows.map(\.duration) == Array(repeating: .hours(1), count: 4))
        // An entry with two tags counts once.
        #expect(rows.reduce(Duration.zero) { $0 + $1.duration } == .hours(4))
    }

    @Test("Beyond five rows the rest become Other, and thirds round to 34, 33 and 33")
    func other() throws {
        let all = tags(7)
        let entries = all.enumerated().map { index, tag in workday(7, hours: Double(7 - index), from: 0, tags: [tag.id])
        }
        let rows = report(aggregates(entries.map { $0 }, tagOrder: all.map(\.id))).categories

        #expect(rows.count == 6)
        #expect(rows.last?.kind == .other)
        #expect(rows.last?.duration == .hours(3))
        #expect(rows.map(\.percent).reduce(0, +) == 100)

        let thirds = report(
            aggregates(
                all.prefix(3).map { workday(7, hours: 1, tags: [$0.id]) }, tagOrder: all.map(\.id))
        ).categories
        #expect(thirds.map(\.percent) == [34, 33, 33])
    }

    @Test("The heatmap has 12 weeks of weekday cells, none after today, with five levels")
    func heatmap() throws {
        let data = aggregates([
            workday(7, hours: 8), workday(8, hours: 4), workday(9, hours: 3), workday(3, hours: 1),
            workday(4, hours: 0.5),
        ])
        let weeks = report(data).heatmap

        #expect(weeks.count == 12)
        #expect(weeks.allSatisfy { $0.count == 7 })
        let current = try #require(weeks.last)
        #expect(current.map { $0?.day } == [decDay(7), decDay(8), decDay(9), nil, nil, nil, nil])
        #expect(current.compactMap { $0?.level } == [4, 3, 2])
        #expect(weeks.first?.first??.day == DayKey(year: 2026, month: 9, day: 21))
        let previous = try #require(weeks.dropLast().last)
        #expect(previous[3]?.level == 1 && previous[4]?.level == 1)
        #expect(previous[0]?.level == 0)

        var sundayFirst = berlin
        sundayFirst.firstWeekday = 1
        let sunday = report(data, calendar: sundayFirst).heatmap
        #expect(sunday.last?.first??.day == decDay(6))
        #expect(sunday.last?.compactMap { $0 }.count == 4)
    }

    @Test("The streak counts working days with at least half a target; days off and an empty today don't break it")
    func streak() {
        let entries = [workday(7, hours: 4), workday(8, hours: 5), workday(4, hours: 1)]
        #expect(report(aggregates(entries)).streak == AnalyticsReport.Streak(days: 2, reachedLimit: false))
        // Today reaching half adds a day; a day off with time adds one too.
        #expect(report(aggregates(entries + [workday(9, hours: 4)])).streak.days == 3)
        #expect(report(aggregates(entries + [workday(6, hours: 1)])).streak.days == 3)
        // Today short of half neither adds nor breaks.
        #expect(report(aggregates(entries + [workday(9, hours: 1)])).streak.days == 2)
    }

    @Test("The streak stops where the data starts, and says when it reached the lookback")
    func limits() {
        let days = (0..<10).compactMap { decDay(9).adding(days: -$0) }
        let recent = days.map { workday($0.day, hours: 8) }
        #expect(report(aggregates(recent, targets: weekdayTargets(hours: 8))).streak.reachedLimit == false)

        let everyDay = (0..<400).compactMap { offset -> TimeEntry? in
            guard let start = berlin.date(byAdding: .day, value: -offset, to: dec(9, 9)) else { return nil }
            return timelineEntry("d", start, start.addingTimeInterval(3_600))
        }
        var targets: [DayKey: Duration] = [:]
        for entry in everyDay { targets[DayKey(entry.startedAt, calendar: berlin)] = .hours(1) }
        let long = report(aggregates(everyDay, targets: targets)).streak
        #expect(long == AnalyticsReport.Streak(days: 366, reachedLimit: true))
    }
}
