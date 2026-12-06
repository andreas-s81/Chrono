import ChronoCore
import Foundation
import Testing

@Suite("AnalyticsPeriod (spec analytics D1, D3, D15)")
struct AnalyticsPeriodTests {
    private func day(_ year: Int, _ month: Int, _ day: Int) -> DayKey { DayKey(year: year, month: month, day: day) }

    @Test("Fixed ranges end today and the previous period is as long, directly before")
    func fixed() throws {
        let today = day(2026, 12, 9)
        for (range, length) in [(AnalyticsRange.sevenDays, 7), (.thirtyDays, 30), (.ninetyDays, 90)] {
            let period = AnalyticsPeriod.make(range, today: today)
            #expect(period.days.count == length)
            #expect(period.days.last == today)
            #expect(period.previousDays.count == length)
            #expect(period.previousDays.last == period.days.first?.adding(days: -1))
            #expect(period.today == today)
        }
        let week = AnalyticsPeriod.make(.sevenDays, today: today)
        #expect(week.days.first == day(2026, 12, 3))
        #expect(week.previousDays.first == day(2026, 11, 26))
        #expect(week.previousWholeDays.count == 6)
        #expect(week.previousLastDay == day(2026, 12, 2))
    }

    @Test("The year to date starts on 1 January; the previous period is the same dates a year earlier")
    func yearToDate() {
        let period = AnalyticsPeriod.make(.yearToDate, today: day(2026, 3, 1))
        #expect(period.days.count == 31 + 28 + 1)
        #expect(period.days.first == day(2026, 1, 1))
        #expect(period.previousDays.first == day(2025, 1, 1))
        #expect(period.previousDays.last == day(2025, 3, 1))

        let first = AnalyticsPeriod.make(.yearToDate, today: day(2027, 1, 1))
        #expect(first.days == [day(2027, 1, 1)])
        #expect(first.previousDays == [day(2026, 1, 1)])
    }

    @Test("29 February has the 28th as its match in a common year, and leap years count their extra day")
    func leapDay() {
        let leap = AnalyticsPeriod.make(.yearToDate, today: day(2028, 2, 29))
        #expect(leap.days.count == 31 + 29)
        #expect(leap.previousDays.last == day(2027, 2, 28))
        let after = AnalyticsPeriod.make(.thirtyDays, today: day(2028, 3, 10))
        #expect(after.days.first == day(2028, 2, 10))
        #expect(after.days.contains(day(2028, 2, 29)))
        let year = AnalyticsPeriod.make(.yearToDate, today: day(2028, 12, 31))
        #expect(year.days.count == 366)
    }

    @Test("Intervals run from midnight to midnight; the entry window reaches the streak's lookback")
    func intervals() throws {
        let period = AnalyticsPeriod.make(.sevenDays, today: decDay(9))
        #expect(period.interval(calendar: berlin) == DateInterval(start: dec(3, 0), end: dec(10, 0)))
        let november26 = try #require(berlin.date(from: DateComponents(year: 2026, month: 11, day: 26)))
        #expect(period.previousWholeInterval(calendar: berlin) == DateInterval(start: november26, end: dec(2, 0)))
        #expect(period.previousLastInterval(calendar: berlin) == DateInterval(start: dec(2, 0), end: dec(3, 0)))
        let window = try #require(period.entryInterval(calendar: berlin))
        #expect(window.end == dec(10, 0))
        #expect(window.start == berlin.startOfDay(for: try #require(decDay(9).adding(days: -365)?.noon(in: berlin))))

        let year = AnalyticsPeriod.make(.yearToDate, today: DayKey(year: 2026, month: 12, day: 9))
        let yearWindow = try #require(year.entryInterval(calendar: berlin))
        // The streak's lookback (a year back from today) starts earlier than 1 January.
        #expect(
            yearWindow.start == berlin.startOfDay(for: try #require(decDay(9).adding(days: -365)?.noon(in: berlin))))
        #expect(yearWindow.end == dec(10, 0))

        let newYear = AnalyticsPeriod.make(.yearToDate, today: DayKey(year: 2027, month: 1, day: 1))
        // One day against one day: the whole days before the last are none, and `nil` must not mean all time.
        #expect(newYear.previousWholeDays.isEmpty)
        #expect(newYear.previousWholeInterval(calendar: berlin) == nil)
    }

    @Test("The same moment on the previous period's last day has today's wall-clock time")
    func sameMoment() throws {
        let period = AnalyticsPeriod.make(.sevenDays, today: decDay(9))
        #expect(period.sameMoment(as: dec(9, 15, 20), calendar: berlin) == dec(2, 15, 20))
        let empty = AnalyticsPeriod(range: .sevenDays, days: [], previousDays: [])
        #expect(empty.sameMoment(as: dec(9, 15), calendar: berlin) == nil)
        #expect(empty.interval(calendar: berlin) == nil)
        #expect(empty.entryInterval(calendar: berlin) == nil)
        #expect(empty.previousLastInterval(calendar: berlin) == nil)
        #expect(AnalyticsRange.allCases.map(\.id).count == 4)
        #expect(AnalyticsRange.standard == .thirtyDays)
    }
}
