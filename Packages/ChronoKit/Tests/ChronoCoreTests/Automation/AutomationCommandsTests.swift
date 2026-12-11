import ChronoCore
import Foundation
import Synchronization
import Testing

/// Records each lunch question `AutomationCommands` hands on.
private final class LunchRecorder: Sendable {
    private let asked = Mutex<[Date?]>([])
    var questions: [Date?] { asked.withLock { $0 } }

    func ask(_ end: Date?) {
        asked.withLock { $0.append(end) }
    }
}

/// `AutomationCommands` over a `ServiceHarness` (tag `deepwork`, clock at 09:00, default schedule: lunch 45 min
/// after 5 h).
private struct CommandsHarness {
    let base: ServiceHarness
    let lunch = LunchRecorder()
    let commands: AutomationCommands

    init() async throws {
        base = try await ServiceHarness()
        let lunch = self.lunch
        commands = AutomationCommands(
            stores: base.stores.stores, timer: base.service, time: base.clock, calendar: berlin,
            builtInTitle: "Work",
            askAboutLunch: { lunch.ask($0) })
    }

    var session: ActiveSession? {
        get async throws { try await base.stores.activeSession.load() }
    }
}

@Suite("AutomationCommands", .timeLimit(.minutes(1)))
struct AutomationCommandsTests {
    @Test("Start with a title and a tag by name or short code starts that session")
    func start() async throws {
        let harness = try await CommandsHarness()
        var coded = harness.base.tag
        coded.shortCode = "DW"
        try await harness.base.stores.tags.update(coded)
        let outcome = try await harness.commands.run(
            .start(title: "Review", tags: [TagReference("dw"), TagReference("DeepWork")]))
        let session = try #require(try await harness.session)
        #expect(outcome == .done(session))
        #expect(session.title == "Review")
        #expect(session.tagIDs == [harness.base.tag.id])
    }

    @Test("Start without a title starts now with the default title: the one set, else the built-in one (D24)")
    func startUntitled() async throws {
        let harness = try await CommandsHarness()
        _ = try await harness.commands.run(.start(title: nil, tags: []))
        let session = try #require(try await harness.session)
        #expect(session.title == "Work")
        #expect(session.firstStartedAt == at(0))

        try await ScheduleRepository.save(settings { $0.defaultTitle = "Admin" }, to: harness.base.stores.settings)
        _ = try await harness.commands.run(.start(title: "  ", tags: []))
        #expect(try await harness.session?.title == "Admin")
    }

    @Test("An unknown or archived tag changes nothing")
    func unknownTag() async throws {
        let harness = try await CommandsHarness()
        var archived = harness.base.tag
        archived.isArchived = true
        try await harness.base.stores.tags.update(archived)
        await #expect(throws: AutomationError.unknownTag("deepwork")) {
            try await harness.commands.run(.start(title: "x", tags: [TagReference("deepwork")]))
        }
        await #expect(throws: AutomationError.unknownTag("nope")) {
            try await harness.commands.run(.start(title: "x", tags: [TagReference("nope")]))
        }
        #expect(try await harness.session == nil)
    }

    @Test("Start while a session runs logs it and starts the new one (D11)")
    func switches() async throws {
        let harness = try await CommandsHarness()
        _ = try await harness.commands.run(.start(title: "First", tags: []))
        harness.base.clock.now = at(45)
        _ = try await harness.commands.run(.start(title: "Second", tags: []))
        #expect(try await harness.base.entries().map(\.title) == ["First"])
        #expect(try await harness.session?.title == "Second")
    }

    @Test("Start while a long session runs asks about lunch and changes nothing (D7)")
    func switchAsksAboutLunch() async throws {
        let harness = try await CommandsHarness()
        _ = try await harness.commands.run(.start(title: "Long", tags: []))
        harness.base.clock.now = at(6 * 60)
        let outcome = try await harness.commands.run(.start(title: "Next", tags: []))
        #expect(outcome == .askedAboutLunch(endingAt: nil))
        #expect(harness.lunch.questions == [nil])
        #expect(try await harness.session?.title == "Long")
        #expect(try await harness.base.entries().isEmpty)
    }

    @Test("Stop logs the session; under a minute it is discarded")
    func stop() async throws {
        let harness = try await CommandsHarness()
        _ = try await harness.commands.run(.start(title: "Work", tags: []))
        harness.base.clock.now = at(30)
        #expect(try await harness.commands.run(.stop) == .done(nil))
        #expect(try await harness.base.entries().map(\.activeDuration) == [.minutes(30)])

        _ = try await harness.commands.run(.start(title: "Blip", tags: []))
        harness.base.clock.now = at(30.5)
        #expect(try await harness.commands.run(.stop) == .done(nil))
        #expect(try await harness.session == nil)
        #expect(try await harness.base.entries().count == 1)
    }

    @Test("Stop after 6 h without a break asks about lunch and logs nothing")
    func stopAsksAboutLunch() async throws {
        let harness = try await CommandsHarness()
        _ = try await harness.commands.run(.start(title: "Long", tags: []))
        harness.base.clock.now = at(6 * 60)
        #expect(try await harness.commands.run(.stop) == .askedAboutLunch(endingAt: nil))
        #expect(try await harness.session != nil)
    }

    @Test("Stop ending earlier judges lunch on the shorter span")
    func stopEndingEarlier() async throws {
        let harness = try await CommandsHarness()
        let started = try await harness.base.service.start(SessionDraft(title: "Work"))
        harness.base.clock.now = at(20 * 60)
        let short = try await harness.commands.stop(endingAt: at(4 * 60), expecting: started.firstStartedAt)
        #expect(short == .done(nil))
        #expect(try await harness.base.entries().map(\.endedAt) == [at(4 * 60)])

        let next = try await harness.base.service.start(SessionDraft(title: "Long"))
        harness.base.clock.now = at(40 * 60)
        let end = at(20 * 60 + 6 * 60)
        let long = try await harness.commands.stop(endingAt: end, expecting: next.firstStartedAt)
        #expect(long == .askedAboutLunch(endingAt: end))
        #expect(harness.lunch.questions == [end])
    }

    @Test("With Auto-deduct, stop and a switching start log with the deduction and ask nothing (D7, D11)")
    func automaticLunch() async throws {
        let harness = try await CommandsHarness()
        var settings = ScheduleDefaults.settings
        settings.automation.lunch.mode = .automatic
        try await ScheduleRepository.save(settings, to: harness.base.stores.settings)

        _ = try await harness.commands.run(.start(title: "Long", tags: []))
        harness.base.clock.now = at(6 * 60)
        #expect(try await harness.commands.run(.stop) == .done(nil))

        _ = try await harness.commands.run(.start(title: "Longer", tags: []))
        harness.base.clock.now = at(12 * 60)
        _ = try await harness.commands.run(.start(title: "Next", tags: []))

        #expect(harness.lunch.questions.isEmpty)
        #expect(try await harness.base.entries().map(\.activeDuration) == [.minutes(315), .minutes(315)])
        #expect(try await harness.session?.title == "Next")
    }

    @Test("Stop for a session that has ended or changed is refused")
    func stopStale() async throws {
        let harness = try await CommandsHarness()
        await #expect(throws: AutomationError.timer(.noActiveSession)) { try await harness.commands.run(.stop) }
        _ = try await harness.commands.run(.start(title: "Work", tags: []))
        await #expect(throws: AutomationError.timer(.sessionChanged)) {
            try await harness.commands.stop(endingAt: nil, expecting: at(-10))
        }
    }

    @Test("Pause, resume and toggle reach the timer")
    func pauseResumeToggle() async throws {
        let harness = try await CommandsHarness()
        await #expect(throws: AutomationError.timer(.noActiveSession)) { try await harness.commands.run(.pause) }
        _ = try await harness.commands.run(.start(title: "Work", tags: []))
        harness.base.clock.now = at(10)
        #expect(try await harness.commands.run(.pause) == .done(try await harness.session))
        #expect(try await harness.session?.isRunning == false)
        harness.base.clock.now = at(20)
        _ = try await harness.commands.run(.resume)
        #expect(try await harness.session?.isRunning == true)
        _ = try await harness.commands.run(.toggle)
        #expect(try await harness.session?.isRunning == false)
    }

    @Test("The summary names the session, its tags, its active time and whether it runs")
    func summary() async throws {
        let harness = try await CommandsHarness()
        #expect(try await harness.commands.summary() == nil)
        _ = try await harness.commands.run(.start(title: "Review", tags: [TagReference("deepwork")]))
        harness.base.clock.now = at(30)
        _ = try await harness.commands.run(.pause)
        harness.base.clock.now = at(50)
        let summary = try await harness.commands.summary()
        #expect(
            summary == SessionSummary(title: "Review", tagNames: ["deepwork"], active: .minutes(30), isRunning: false))
    }

    @Test("Only tags that aren't archived can be started with, in the catalog's order")
    func startableTags() async throws {
        let harness = try await CommandsHarness()
        let second = Tag(name: "ops", colorHex: "#ff6b35", sortOrder: 1)
        var archived = Tag(name: "old", colorHex: "#ff6b35", sortOrder: 2)
        archived.isArchived = true
        try await harness.base.stores.tags.insert(second)
        try await harness.base.stores.tags.insert(archived)
        #expect(try await harness.commands.startableTags().map(\.name) == ["deepwork", "ops"])
    }

    @Test("The idle stop logs the session ending at the idle start")
    func idleStop() async throws {
        let harness = try await CommandsHarness()
        let started = try await harness.base.service.start(SessionDraft(title: "Work"))
        harness.base.clock.now = at(22 * 60)
        await harness.commands.stopAtIdle(at(4 * 60), expecting: started.firstStartedAt)
        #expect(try await harness.base.entries().map(\.endedAt) == [at(4 * 60)])
        #expect(try await harness.session == nil)
    }
}
