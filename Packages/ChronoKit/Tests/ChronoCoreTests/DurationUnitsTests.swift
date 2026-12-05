import ChronoCore
import Testing

@Suite("Duration units")
struct DurationUnitsTests {
    @Test("Minutes and hours are exact")
    func units() {
        #expect(Duration.minutes(45) == .seconds(2_700))
        #expect(Duration.hours(8) == .seconds(28_800))
        #expect(Duration.minutes(0) == .zero)
    }
}
