import ChronoCore
import Testing

@testable import ChronoFeatures

@Suite("Timeline words built whole (NFR MN5)")
struct TimelineStringsTests {
    @Test("Signed amounts and overlap items read as one string each")
    func composed() {
        #expect(TimelineStrings.increase("2h") == "+2h")
        #expect(TimelineStrings.decrease("2h") == "−2h")
        #expect(TimelineStrings.overlapItem("Standup", "9:00–9:15") == "Standup (9:00–9:15)")
    }

    @Test("Every reason the default workday can't be logged has words")
    func workdayReasons() {
        let reasons: [DefaultWorkday.Refusal] = [
            .future, .noTarget, .dayOff(.vacation), .dayOff(.timeOffInLieu), .hasEntries, .timerRunning, .tooEarly,
        ]
        #expect(Set(reasons.map(TimelineStrings.workdayUnavailable)).count == reasons.count)
        #expect(TimelineStrings.workdayUnavailable(.dayOff(.sick)) == "This day is marked as Sick day.")
    }
}
