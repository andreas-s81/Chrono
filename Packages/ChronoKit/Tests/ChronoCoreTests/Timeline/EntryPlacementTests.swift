import ChronoCore
import Foundation
import Testing

private func span(_ from: Date, _ to: Date) -> DateInterval { DateInterval(start: from, end: to) }

@Suite("EntryPlacement (spec timeline D8, D11, D17)")
struct EntryPlacementTests {
    private func drag(_ from: Double, _ to: Double, day: Int = 7, step: Int = 15, now: Date = dec(31, 0))
        -> DateInterval?
    {
        EntryPlacement.dragged(
            on: decDay(day), from: from, to: to, stepMinutes: step, at: now, calendar: berlin)
    }

    @Test("A drag snaps outwards to the step, either direction, at least one step, within the day")
    func snapping() {
        #expect(drag(14.1, 16.4) == span(dec(7, 14), dec(7, 16, 30)))
        #expect(drag(16.4, 14.1) == span(dec(7, 14), dec(7, 16, 30)))
        #expect(drag(9, 9) == span(dec(7, 9), dec(7, 9, 15)))
        #expect(drag(9.2, 9.3, step: 60) == span(dec(7, 9), dec(7, 10)))
        #expect(drag(23.9, 26) == span(dec(7, 23, 45), dec(8, 0)))
        #expect(drag(-2, 0.1) == span(dec(7, 0), dec(7, 0, 15)))
    }

    @Test("The part after now is cut off; a drag in the future gives nothing")
    func future() {
        #expect(drag(14, 18, now: dec(7, 15, 7)) == span(dec(7, 14), dec(7, 15, 7)))
        #expect(drag(16, 18, now: dec(7, 15)) == nil)
        #expect(drag(15, 18, now: dec(7, 15)) == nil)
    }

    @Test("A duplicate follows the original, or ends now when that would reach the future")
    func duplicate() {
        let entry = timelineEntry("a", dec(7, 9), dec(7, 10, 30))
        #expect(
            EntryPlacement.duplicate(of: entry, at: dec(7, 18), calendar: berlin) == span(dec(7, 10, 30), dec(7, 12)))
        #expect(
            EntryPlacement.duplicate(of: entry, at: dec(7, 11), calendar: berlin) == span(dec(7, 9, 30), dec(7, 11)))
    }

    private func preset(_ day: Int, entries: [TimeEntry] = [], now: Date) -> DateInterval? {
        EntryPlacement.preset(
            on: decDay(day), length: .minutes(45),
            context: EntryPlacement.DayContext(entries: entries, coreStart: TimeOfDay(hour: 9)), at: now,
            calendar: berlin)
    }

    @Test("Today a preset ends now, and never starts before midnight")
    func presetToday() {
        #expect(preset(7, now: dec(7, 15, 30)) == span(dec(7, 14, 45), dec(7, 15, 30)))
        #expect(preset(7, now: dec(7, 0, 20)) == span(dec(7, 0), dec(7, 0, 20)))
        #expect(preset(7, now: dec(7, 0)) == nil)
    }

    @Test("A past day's preset follows its last entry, or starts at the core window; none for the future")
    func presetOtherDays() {
        let entries = [
            timelineEntry("early", dec(7, 8), dec(7, 17, 15)),
            timelineEntry("late start", dec(7, 10), dec(7, 11)),
            timelineEntry("other day", dec(6, 9), dec(6, 22)),
        ]
        #expect(preset(7, entries: entries, now: dec(9, 0)) == span(dec(7, 17, 15), dec(7, 18)))
        #expect(preset(8, entries: entries, now: dec(9, 0)) == span(dec(8, 9), dec(8, 9, 45)))
        #expect(preset(10, now: dec(9, 0)) == nil)
    }

    @Test("A past day's preset that would reach past now is cut there")
    func presetNearNow() {
        let entries = [timelineEntry("late", dec(7, 22), dec(7, 23, 50))]
        #expect(preset(7, entries: entries, now: dec(8, 0, 5)) == span(dec(7, 23, 50), dec(8, 0, 5)))
    }
}
