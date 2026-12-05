import ChronoCore
import Foundation
import Testing

@Suite("Duration.between")
struct DurationBetweenTests {
    private let start = Date(timeIntervalSinceReferenceDate: 815_000_000)

    @Test("A positive gap is exact to the millisecond")
    func positiveGap() {
        let end = start.addingTimeInterval(6_141.937)
        #expect(Duration.between(start, end) == .milliseconds(6_141_937))
    }

    @Test("A negative gap is signed")
    func negativeGap() {
        let end = start.addingTimeInterval(-90.5)
        #expect(Duration.between(start, end) == .milliseconds(-90_500))
    }

    @Test("The same instant is zero")
    func zeroGap() {
        #expect(Duration.between(start, start) == .zero)
    }

    @Test("Anything below a millisecond is rounded away")
    func subMillisecond() {
        #expect(Duration.between(start, start.addingTimeInterval(0.000_4)) == .zero)
        #expect(Duration.between(start, start.addingTimeInterval(2.000_6)) == .milliseconds(2_001))
    }

    @Test("Floating-point noise in a decimal gap doesn't lose a millisecond")
    func decimalNoise() {
        var date = start
        for _ in 0..<1_000 { date = date.addingTimeInterval(1.4) }
        #expect(Duration.between(start, date) == .seconds(1_400))
    }
}
