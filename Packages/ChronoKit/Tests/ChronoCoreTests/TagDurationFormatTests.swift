import ChronoCore
import Foundation
import Testing

@Suite("DurationFormat for tags (spec tags D14)")
struct TagDurationFormatTests {
    private let posix = Locale(identifier: "en_US_POSIX")

    @Test(
        "hoursCompact: whole hours from 1 h, minutes below, floored",
        arguments: [
            (Duration.zero, "0h"), (.minutes(45), "45m"), (.seconds(3_599), "59m"), (.hours(1), "1h"),
            (.minutes(1_139), "18h"),
        ])
    func hoursCompact(duration: Duration, expected: String) {
        #expect(duration.formatted(DurationFormat.hoursCompact.locale(posix)) == expected)
    }

    @Test("targetHours: one decimal", arguments: [(Duration.hours(18), "18.0h"), (.minutes(2_250), "37.5h")])
    func targetHours(duration: Duration, expected: String) {
        #expect(duration.formatted(DurationFormat.targetHours.locale(posix)) == expected)
    }

    @Test("hoursSpoken: the same rule, with units spelled out for VoiceOver")
    func hoursSpoken() {
        #expect(Duration.minutes(1_100).formatted(DurationFormat.hoursSpoken.locale(posix)) == "18 hours")
        #expect(Duration.minutes(45).formatted(DurationFormat.hoursSpoken.locale(posix)) == "45 minutes")
    }

    @Test(
        "compact: hours and minutes, zero units left out",
        arguments: [
            (Duration.minutes(860), "14h 20m"), (.hours(18), "18h"), (.minutes(32_205), "536h 45m"),
            (.seconds(59), "0m"),
        ])
    func compact(duration: Duration, expected: String) {
        #expect(duration.formatted(DurationFormat.compact.locale(posix)) == expected)
    }
}
