import ChronoCore
import Foundation
import Testing

@Suite("TimeSource")
struct TimeSourceTests {
    @Test("SystemTimeSource reports the current wall-clock time")
    func systemTimeSourceMatchesSystemClock() {
        let source: any TimeSource = SystemTimeSource()
        let drift = abs(source.now.timeIntervalSince(Date()))
        #expect(drift < 1.0)
    }
}

@Suite("ShiftedTimeSource")
struct ShiftedTimeSourceTests {
    @Test("Starts at the chosen time and runs on with its base clock, at the stored millisecond")
    func runsOn() {
        let base = ManualTimeSource(Date(timeIntervalSinceReferenceDate: 1_000_000))
        let start = Date(timeIntervalSinceReferenceDate: 500_000)
        let clock = ShiftedTimeSource(startingAt: start, base: base)
        #expect(clock.now == start.atStoredMillisecond)

        base.now = base.now.addingTimeInterval(90.5)
        #expect(clock.now == start.addingTimeInterval(90.5).atStoredMillisecond)
    }
}
