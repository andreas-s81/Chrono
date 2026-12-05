import ChronoCore
import Foundation
import Testing

@Suite("DurationFormat.clock")
struct DurationFormatTests {
    private let posix = Locale(identifier: "en_US_POSIX")

    private func clock(_ duration: Duration) -> String {
        duration.formatted(DurationFormat.clock.locale(posix))
    }

    @Test("Zero shows as 00:00:00")
    func zero() {
        #expect(clock(.zero) == "00:00:00")
    }

    @Test("Fractions are floored, never rounded up")
    func floors() {
        #expect(clock(.milliseconds(6_141_900)) == "01:42:21")
        #expect(clock(.milliseconds(59_999)) == "00:00:59")
    }

    @Test("Hours past 24 don't wrap")
    func longSessions() {
        #expect(clock(.seconds(90_187)) == "25:03:07")
    }
}
