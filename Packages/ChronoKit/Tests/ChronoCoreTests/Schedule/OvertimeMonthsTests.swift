import ChronoCore
import Foundation
import Testing

/// The balance by month (spec schedule D25, analytics D21, D23).
@Suite("Overtime by month")
struct OvertimeMonthsTests {
    private func entry(_ key: DayKey, hours: Double, hour: Int = 9) -> TimeEntry {
        let start =
            berlin.date(from: DateComponents(year: key.year, month: key.month, day: key.day, hour: hour))
            ?? .distantPast
        return TimeEntry(
            title: "Work", startedAt: start, endedAt: start.addingTimeInterval(hours * 3_600),
            activeDuration: .seconds(hours * 3_600))
    }

    /// 8 h on every weekday from `first` through `last`.
    private func weekdayTargets(_ first: DayKey, _ last: DayKey) -> [DayKey: Duration] {
        var targets: [DayKey: Duration] = [:]
        var current: DayKey? = first
        while let key = current, key <= last {
            let weekday = key.weekday
            targets[key] = weekday == .saturday || weekday == .sunday ? .zero : .hours(8)
            current = key.adding(days: 1)
        }
        return targets
    }

    private func breakdown(_ entries: [TimeEntry], targets: [DayKey: Duration], today: DayKey) -> OvertimeBreakdown {
        guard let days = OvertimeRules.days(entries: entries, today: today, calendar: berlin) else { return .empty }
        let tallies = OvertimeRules.tallies(entries: entries, targets: targets, days: days, calendar: berlin)
        return OvertimeRules.months(tallies: tallies, today: today, count: 12, calendar: berlin)
    }

    @Test(
        "Twelve months end with the current one; months before the first entry and today's own month on the 1st have nothing"
    )
    func shape() {
        let entries = [entry(day(3, 18), hours: 8)]
        let targets = weekdayTargets(day(3, 18), day(12, 31))
        let december = breakdown(entries, targets: targets, today: day(12, 1))

        #expect(december.months.map(\.firstDay) == (1...12).map { day($0, 1) })
        #expect(
            december.months.prefix(2).allSatisfy { $0.tally == nil }, "January and February are before the first entry")
        #expect(december.months[2].tally != nil)
        #expect(december.months[11].tally == nil, "on 1 December nothing of December is counted yet")
        #expect(december.months[10].tally?.target == .hours(8 * 21), "November runs through the 30th")
        #expect(december.earlier == nil)
    }

    @Test("Each month sums its days; seed + earlier + months equal the balance")
    func sums() throws {
        // From March 2025 on: four hours over in one March week, three under in April.
        let first = day(3, 2, year: 2025)
        let today = day(12, 7)
        let targets = weekdayTargets(first, today)
        var entries: [TimeEntry] = []
        var current: DayKey? = first
        while let key = current, key < today {
            if targets[key] == .hours(8) {
                let hours = key == day(3, 4) ? 12.0 : key == day(4, 8) ? 5.0 : 8.0
                entries.append(entry(key, hours: hours))
            }
            current = key.adding(days: 1)
        }
        entries.append(entry(first, hours: 0.5, hour: 20))  // a Sunday: all extra

        let result = breakdown(entries, targets: targets, today: today)
        let march = try #require(result.months.first { $0.firstDay == day(3, 1) })
        let april = try #require(result.months.first { $0.firstDay == day(4, 1) })
        #expect(march.tally?.overtime == .hours(4))
        #expect(april.tally?.overtime == .hours(-3))
        #expect(result.months.first?.firstDay == day(1, 1), "twelve months end with December 2026")
        #expect(result.earlier?.overtime == .minutes(30), "2025 is earlier: the half hour on the first Sunday")

        let days = try #require(OvertimeRules.days(entries: entries, today: today, calendar: berlin))
        let balance = OvertimeRules.accrued(entries: entries, targets: targets, days: days, calendar: berlin)
        let total = result.months.compactMap(\.tally).reduce(result.earlier?.overtime ?? .zero) { $0 + $1.overtime }
        #expect(total == balance)
    }

    @Test("A leap February and a month with a clock change count whole days")
    func calendarEdges() throws {
        let first = day(1, 1, year: 2028)
        let targets = weekdayTargets(first, day(4, 30, year: 2028))
        let entries = [entry(first, hours: 1)]
        let result = breakdown(entries, targets: targets, today: day(4, 1, year: 2028))
        let february = try #require(result.months.first { $0.firstDay == day(2, 1, year: 2028) })
        let march = try #require(result.months.first { $0.firstDay == day(3, 1, year: 2028) })
        #expect(february.tally?.target == .hours(8 * 21), "29 days, 21 of them weekdays")
        #expect(march.tally?.target == .hours(8 * 23), "the clocks go forward on 26 March; every day still counts once")
    }

    @Test("Tallies count an entry on the day it starts, by active time")
    func tallies() {
        let late = entry(day(12, 3), hours: 3, hour: 23)
        let tallies = OvertimeRules.tallies(
            entries: [late], targets: [day(12, 3): .hours(8)], days: day(12, 3)...day(12, 4), calendar: berlin)
        #expect(tallies[day(12, 3)] == OvertimeTally(logged: .hours(3), target: .hours(8)))
        #expect(tallies[day(12, 4)] == .zero)
    }
}

@Suite("Ledger hours format (spec analytics D20, D23)")
struct LedgerHoursFormatTests {
    private let english = Locale(identifier: "en_US_POSIX")

    @Test("Two decimals, rounded half away from zero, signed where asked")
    func formats() {
        #expect((Duration.hours(162) + .minutes(30)).formatted(DurationFormat.ledgerHours.locale(english)) == "162.50")
        #expect(Duration.hours(13).formatted(DurationFormat.overtimeTotal.locale(english)) == "+13.00h")
        #expect(Duration.hours(-3).formatted(DurationFormat.ledgerOvertime.locale(english)) == "-3.00")
        #expect(Duration.minutes(20).formatted(DurationFormat.ledgerOvertime.locale(english)) == "+0.33")
        #expect(Duration.seconds(18).formatted(DurationFormat.ledgerOvertime.locale(english)) == "+0.01")
        #expect(Duration.seconds(-3).formatted(DurationFormat.ledgerOvertime.locale(english)) == "0.00")
        #expect(Duration.zero.formatted(DurationFormat.overtimeTotal.locale(english)) == "0.00h")
    }

    @Test("The decimal separator follows the locale")
    func locale() {
        let german = Locale(identifier: "de_DE")
        #expect((Duration.hours(37) + .minutes(30)).formatted(DurationFormat.ledgerOvertime.locale(german)) == "+37,50")
    }
}
