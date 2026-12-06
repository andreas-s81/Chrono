import ChronoCore
import Foundation
import Testing

@Suite("Editing a schedule draft (spec schedule D2–D4)")
struct ScheduleEditingTests {
    @Test("Flexible starts from the even split in half hours and sums to the week")
    func toFlexible() throws {
        var draft = settings {
            $0.activeDays = [.monday, .tuesday, .wednesday]
        }
        draft.setFlexible(true, firstWeekday: 2)

        #expect(
            draft.distribution
                == .flexible([.monday: .minutes(810), .tuesday: .minutes(810), .wednesday: .hours(13)]))
        #expect(draft.isFlexible)
        #expect(draft.isValid)
        draft.setFlexible(true, firstWeekday: 2)
        draft.setHours(.hours(2), for: .monday)
        draft.setFlexible(false, firstWeekday: 2)
        #expect(draft.distribution == .even)
        draft.setHours(.hours(2), for: .monday)
        #expect(draft.distribution == .even)
    }

    @Test("Days switch on and off, with an average share in Flexible")
    func activeDays() {
        var draft = settings()
        draft.setFlexible(true, firstWeekday: 2)
        draft.setActive(.saturday, true)
        #expect(draft.dailyHours(firstWeekday: 2)[.saturday] == .minutes(390))
        draft.setActive(.monday, false)
        #expect(draft.dailyHours(firstWeekday: 2)[.monday] == .zero)
        #expect(!draft.activeDays.contains(.monday))

        var even = settings()
        even.setActive(.friday, false)
        #expect(even.dailyHours(firstWeekday: 2)[.monday] == .hours(10))
    }

    @Test("Hours stay inside their ranges")
    func ranges() {
        var draft = settings()
        draft.stepWeeklyTarget(up: true)
        #expect(draft.weeklyTarget == .minutes(40 * 60 + 30))
        draft.weeklyTarget = .hours(112)
        draft.stepWeeklyTarget(up: true)
        #expect(draft.weeklyTarget == .hours(112))
        draft.weeklyTarget = .minutes(30)
        draft.stepWeeklyTarget(up: false)
        #expect(draft.weeklyTarget == .minutes(30))

        draft.setFlexible(true, firstWeekday: 2)
        draft.setHours(.hours(20), for: .monday)
        #expect(draft.dailyHours(firstWeekday: 2)[.monday] == .hours(16))
        draft.setHours(.zero, for: .monday)
        #expect(draft.dailyHours(firstWeekday: 2)[.monday] == .minutes(30))
        draft.setHours(.hours(1), for: .sunday)
        #expect(draft.dailyHours(firstWeekday: 2)[.sunday] == .zero)
    }

    @Test(
        "Hours and minutes keep both units",
        arguments: [(2_400, "40h 00m"), (480, "8h 00m"), (450, "7h 30m"), (80, "1h 20m"), (0, "0h 00m")])
    func hoursAndMinutes(minutes: Int, text: String) {
        let style = DurationFormat.hoursAndMinutes.locale(Locale(identifier: "en_US"))
        #expect(Duration.minutes(minutes).formatted(style) == text)
    }
}
