import ChronoCore
import Foundation
import Testing

/// Spec schedule D26–D31. Mon–Fri 8 h; 2026-08-03 is a Monday.
@Suite("Days off: rules")
struct DayOffRulesTests {
    private let monday3 = day(8, 3)
    private let wednesday5 = day(8, 5)
    private let saturday8 = day(8, 8)

    private func target(
        _ key: DayKey, holidays: Set<DayKey> = [], overrides: [DayKey: Duration] = [:],
        daysOff: [DayKey: DayOffKind] = [:], adjusts: Bool = true
    ) -> Duration {
        DailyTarget.target(
            on: key, settings: settings { $0.holidays.adjustsQuota = adjusts },
            adjustments: TargetAdjustments(holidays: holidays, overrides: overrides, daysOff: daysOff),
            firstWeekday: 2)
    }

    @Test("Vacation and sick days expect nothing; time off in lieu keeps the day's target")
    func kinds() {
        #expect(target(wednesday5) == .hours(8))
        #expect(target(wednesday5, daysOff: [wednesday5: .vacation]) == .zero)
        #expect(target(wednesday5, daysOff: [wednesday5: .sick]) == .zero)
        #expect(target(wednesday5, daysOff: [wednesday5: .timeOffInLieu]) == .hours(8))
    }

    @Test("Vacation and sick beat an override and the adjust switch; time off in lieu keeps an override")
    func precedence() {
        let overrides = [wednesday5: Duration.hours(6)]
        #expect(target(wednesday5, overrides: overrides) == .hours(6))
        #expect(target(wednesday5, overrides: overrides, daysOff: [wednesday5: .sick]) == .zero)
        #expect(target(wednesday5, overrides: overrides, daysOff: [wednesday5: .timeOffInLieu]) == .hours(6))
        // A holiday with the quota not adjusting is a normal day; vacation on it still expects nothing.
        #expect(target(wednesday5, holidays: [wednesday5], daysOff: [wednesday5: .vacation], adjusts: false) == .zero)
        #expect(
            target(wednesday5, holidays: [wednesday5], daysOff: [wednesday5: .timeOffInLieu], adjusts: true) == .zero)
    }

    @Test("Removing a marker restores the override")
    func removing() {
        let overrides = [wednesday5: Duration.hours(6)]
        #expect(target(wednesday5, overrides: overrides, daysOff: [:]) == .hours(6))
    }

    @Test("A week with one vacation day expects 32 h; with one time off in lieu it still expects 40 h")
    func week() {
        func weekly(_ kind: DayOffKind) -> Duration {
            DailyTarget.weeklyTarget(
                containing: berlin.date(from: DateComponents(year: 2026, month: 8, day: 5, hour: 12)) ?? .distantPast,
                settings: settings(), adjustments: TargetAdjustments(daysOff: [wednesday5: kind]), calendar: berlin)
        }
        #expect(weekly(.vacation) == .hours(32))
        #expect(weekly(.sick) == .hours(32))
        #expect(weekly(.timeOffInLieu) == .hours(40))
    }

    @Test("Status carries the marker and the holiday flag, and a day with a marker is off")
    func status() {
        let adjusting = settings { $0.holidays.adjustsQuota = true }
        let adjustments = TargetAdjustments(holidays: [monday3], daysOff: [wednesday5: .timeOffInLieu])
        let marked = DailyTarget.status(on: wednesday5, settings: adjusting, adjustments: adjustments, firstWeekday: 2)
        #expect(marked == DayStatus(target: .hours(8), kind: .timeOffInLieu, isPublicHoliday: false))
        #expect(marked.isOff)
        let holidayStatus = DailyTarget.status(
            on: monday3, settings: adjusting, adjustments: adjustments, firstWeekday: 2)
        #expect(holidayStatus.isPublicHoliday)
        #expect(holidayStatus.target == .zero, "the quota adjusts")
        #expect(holidayStatus.isOff)
        let plain = DailyTarget.status(on: day(8, 4), settings: adjusting, adjustments: adjustments, firstWeekday: 2)
        #expect(!plain.isOff)
    }

    @Test("A day can be marked when its target without a marker is above 0")
    func canMark() {
        func can(_ key: DayKey, _ adjustments: TargetAdjustments = TargetAdjustments()) -> Bool {
            DayOffRules.canMark(
                key, settings: settings { $0.holidays.adjustsQuota = true }, adjustments: adjustments, firstWeekday: 2)
        }
        #expect(can(wednesday5))
        #expect(!can(saturday8))
        #expect(!can(wednesday5, TargetAdjustments(holidays: [wednesday5])))
        #expect(!can(wednesday5, TargetAdjustments(overrides: [wednesday5: .zero])))
        #expect(
            can(wednesday5, TargetAdjustments(daysOff: [wednesday5: .sick])), "an already marked day can be re-marked")
        #expect(can(wednesday5, TargetAdjustments(overrides: [wednesday5: .hours(6)])))
    }

    @Test("The range 3–14 Aug marks 10 days and skips both weekends and a public holiday, naming why")
    func expand() throws {
        let holiday = day(8, 12)
        let result = DayOffRules.expand(
            day(8, 3)...day(8, 14), settings: settings { $0.holidays.adjustsQuota = true },
            adjustments: TargetAdjustments(holidays: [holiday]), firstWeekday: 2)
        #expect(result.markable.count == 9)
        #expect(!result.markable.contains(holiday))
        #expect(result.skipped.map(\.day) == [day(8, 8), day(8, 9), day(8, 12)])
        #expect(result.skipped.map(\.reason) == [.notWorkday, .notWorkday, .publicHoliday])
        let adjusting = DayOffRules.expand(
            day(8, 3)...day(8, 14), settings: settings(), adjustments: TargetAdjustments(holidays: [holiday]),
            firstWeekday: 2)
        #expect(adjusting.markable.count == 10, "with the quota not adjusting, the holiday is a normal day")
        #expect(adjusting.skipped.map(\.day) == [day(8, 8), day(8, 9)])
    }

    @Test("Runs of one kind merge across days that can't be marked, and break at another kind or a gap")
    func rows() {
        var marked: [DayKey: DayOffKind] = [:]
        for key in [day(8, 3), day(8, 4), day(8, 5), day(8, 6), day(8, 7), day(8, 10), day(8, 11)] {
            marked[key] = .vacation
        }
        marked[day(8, 12)] = .sick
        marked[day(8, 21)] = .vacation  // a Friday, with working days since the sick day
        let skippable: (DayKey) -> Bool = {
            !DayOffRules.canMark($0, settings: settings(), adjustments: TargetAdjustments(), firstWeekday: 2)
        }

        let rows = DayOffRules.rows(marked, isSkippable: skippable)

        #expect(rows.map(\.kind) == [.vacation, .sick, .vacation])
        #expect(rows[0].first == day(8, 3))
        #expect(rows[0].last == day(8, 11))
        #expect(rows[0].count == 7, "Fri 7 Aug and Mon 10 Aug are joined over the weekend")
        #expect(rows[1].count == 1)
        #expect(rows[2].first == day(8, 21))
    }

    @Test("Counts per kind in a year")
    func counts() {
        let marked: [DayKey: DayOffKind] = [
            day(8, 3): .vacation, day(8, 4): .vacation, day(9, 1): .sick, day(1, 5, year: 2027): .vacation,
        ]
        #expect(DayOffRules.counts(marked, in: 2026) == [.vacation: 2, .sick: 1])
    }

    @Test("Time off in lieu lowers the balance by the day's target; vacation leaves it as it was (D10)")
    func balance() {
        let days = day(8, 3)...day(8, 7)
        let entries = (3...6).map { dayNumber in
            TimeEntry(
                title: "Work",
                startedAt: berlin.date(from: DateComponents(year: 2026, month: 8, day: dayNumber, hour: 9))!,
                endedAt: berlin.date(from: DateComponents(year: 2026, month: 8, day: dayNumber, hour: 17))!,
                activeDuration: .hours(8))
        }
        func balance(_ kind: DayOffKind) -> Duration {
            var targets: [DayKey: Duration] = [:]
            var current: DayKey? = days.lowerBound
            while let key = current, key <= days.upperBound {
                targets[key] = DailyTarget.target(
                    on: key, settings: settings(), adjustments: TargetAdjustments(daysOff: [day(8, 7): kind]),
                    firstWeekday: 2)
                current = key.adding(days: 1)
            }
            return OvertimeRules.accrued(entries: entries, targets: targets, days: days, calendar: berlin)
        }
        #expect(balance(.vacation) == .zero)
        #expect(balance(.sick) == .zero)
        #expect(balance(.timeOffInLieu) == .hours(-8))
    }
}
