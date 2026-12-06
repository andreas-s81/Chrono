import Testing

@testable import ChronoFeatures

@Suite("Timeline words built whole (NFR MN5)")
struct TimelineStringsTests {
    @Test("Signed amounts, presets and overlap items read as one string each")
    func composed() {
        #expect(TimelineStrings.preset("45m", "Review") == "+45m Review")
        #expect(TimelineStrings.increase("2h") == "+2h")
        #expect(TimelineStrings.decrease("2h") == "−2h")
        #expect(TimelineStrings.overlapItem("Standup", "9:00–9:15") == "Standup (9:00–9:15)")
    }
}
