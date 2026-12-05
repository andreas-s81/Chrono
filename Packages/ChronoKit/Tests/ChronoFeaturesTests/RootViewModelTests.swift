import ChronoFeatures
import Testing

@Suite("RootViewModel")
@MainActor
struct RootViewModelTests {
    @Test("The root window is titled Chrono")
    func titleIsChrono() {
        #expect(RootViewModel().title == "Chrono")
    }
}
