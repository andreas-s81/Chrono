import ChronoCore
import Foundation
import Testing

@Suite("Overtime balance (spec schedule D25)")
struct OvertimeRulesTests {
    private func entry(_ date: Date, hours: Double) -> TimeEntry {
        TimeEntry(
            title: "Work", startedAt: date, endedAt: date.addingTimeInterval(hours * 3_600),
            activeDuration: .seconds(hours * 3_600))
    }

    private func at(_ dayOfMonth: Int, _ hour: Int = 9) -> Date {
        berlin.date(from: DateComponents(year: 2026, month: 12, day: dayOfMonth, hour: hour)) ?? .distantPast
    }

    @Test("It counts from the first entry's day through yesterday, and not at all before that")
    func days() {
        #expect(OvertimeRules.days(entries: [], today: day(12, 7), calendar: berlin) == nil)
        #expect(OvertimeRules.days(entries: [entry(at(7), hours: 1)], today: day(12, 7), calendar: berlin) == nil)
        let entries = [entry(at(5), hours: 1), entry(at(3), hours: 1)]
        #expect(OvertimeRules.days(entries: entries, today: day(12, 7), calendar: berlin) == day(12, 3)...day(12, 6))
    }

    @Test("Extra time adds, a missed day subtracts its target, a day off with time is all extra")
    func accrued() {
        let targets = [day(12, 3): Duration.hours(8), day(12, 4): .hours(8), day(12, 5): .zero, day(12, 6): .zero]
        let entries = [
            entry(at(3), hours: 9), entry(at(5), hours: 2),
            // Today's entry is outside the counted days.
            entry(at(7), hours: 5),
        ]
        let balance = OvertimeRules.accrued(
            entries: entries, targets: targets, days: day(12, 3)...day(12, 6), calendar: berlin)

        // +1 on Thursday, −8 for the empty Friday, +2 on the Saturday off.
        #expect(balance == .hours(-5))
    }

    @Test("An entry counts on the day it starts, even when it runs past midnight")
    func startingDay() {
        let late = entry(at(3, 23), hours: 3)
        let balance = OvertimeRules.accrued(
            entries: [late], targets: [day(12, 3): .hours(8), day(12, 4): .hours(8)], days: day(12, 3)...day(12, 4),
            calendar: berlin)

        #expect(balance == .hours(-13))
    }
}
