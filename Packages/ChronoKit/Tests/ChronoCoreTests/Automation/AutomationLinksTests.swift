import ChronoCore
import Foundation
import Testing

@Suite("AutomationLinks (spec automation D10)", .timeLimit(.minutes(1)))
struct AutomationLinksTests {
    private func links() async throws -> (ServiceHarness, FakeNudgeCenter, AutomationLinks) {
        let harness = try await ServiceHarness()
        let nudges = FakeNudgeCenter()
        let commands = AutomationCommands(
            stores: harness.stores.stores, timer: harness.service, time: harness.clock, calendar: berlin,
            builtInTitle: "Work",
            askAboutLunch: { _ in })
        return (harness, nudges, AutomationLinks(commands: commands, nudges: nudges))
    }

    @Test("A link starts and stops a session and reports nothing")
    func startAndStop() async throws {
        let (harness, nudges, links) = try await links()
        await links.open(try #require(URL(string: "chrono://start?title=Review&tag=deepwork")))
        #expect(try await harness.stores.activeSession.load()?.title == "Review")
        harness.clock.now = at(30)
        await links.open(try #require(URL(string: "chrono://stop")))
        #expect(try await harness.entries().map(\.title) == ["Review"])
        #expect(nudges.refused.isEmpty)
    }

    @Test("A bad link or a refused command changes nothing and says why")
    func refused() async throws {
        let (harness, nudges, links) = try await links()
        await links.open(try #require(URL(string: "chrono://discard")))
        await links.open(try #require(URL(string: "chrono://start?tag=nope")))
        await links.open(try #require(URL(string: "chrono://pause")))
        #expect(
            nudges.refused == [
                .url(.unknownCommand("discard")), .command(.unknownTag("nope")), .command(.timer(.noActiveSession)),
            ])
        #expect(try await harness.stores.activeSession.load() == nil)
    }
}
