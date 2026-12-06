import ChronoCore
import Foundation
import Testing

@Suite("TimelineSpan (spec timeline D2, D20)")
struct TimelineSpanTests {
    private var sundayFirst: Calendar {
        var calendar = berlin
        calendar.firstWeekday = 1
        return calendar
    }

    @Test("A day, the calendar week by the calendar's first weekday, and the whole month")
    func days() {
        #expect(TimelineSpan.days(.day, around: decDay(9), calendar: berlin) == [decDay(9)])
        var monday = berlin
        monday.firstWeekday = 2
        #expect(TimelineSpan.days(.week, around: decDay(9), calendar: monday) == (7...13).map(decDay))
        #expect(TimelineSpan.days(.week, around: decDay(9), calendar: sundayFirst) == (6...12).map(decDay))
        #expect(TimelineSpan.days(.month, around: decDay(9), calendar: berlin) == (1...31).map(decDay))
    }

    @Test("Moving goes by the view's unit, over year ends, and a month move keeps to the shorter month")
    func moving() {
        #expect(
            TimelineSpan.moved(decDay(31), by: 1, scope: .day, calendar: berlin) == DayKey(year: 2027, month: 1, day: 1)
        )
        #expect(TimelineSpan.moved(decDay(9), by: -1, scope: .week, calendar: berlin) == decDay(2))
        #expect(
            TimelineSpan.moved(DayKey(year: 2027, month: 1, day: 31), by: 1, scope: .month, calendar: berlin)
                == DayKey(year: 2027, month: 2, day: 28))
    }

    @Test("The interval runs from the first day's midnight to the midnight after the last")
    func interval() {
        let interval = TimelineSpan.interval(of: [decDay(7), decDay(8)], calendar: berlin)
        #expect(interval == DateInterval(start: dec(7, 0), end: dec(9, 0)))
        #expect(TimelineSpan.interval(of: [], calendar: berlin) == nil)
    }
}
