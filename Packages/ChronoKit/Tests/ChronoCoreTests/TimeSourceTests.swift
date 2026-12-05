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
