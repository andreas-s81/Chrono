import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

/// The timer view model on fakes with a clock the test moves.
@MainActor
struct TimerControlsHarness {
    let stores = InMemoryStores().stores
    let time = ManualTimeSource(december(7, 8))
    let timer: TimerService
    let model: TimerControlsViewModel
    let tag = ChronoCore.Tag(name: "deepwork", colorHex: "#ff6b35", sortOrder: 0)

    init() async throws {
        timer = TimerService(activeSession: stores.activeSession, time: time)
        model = TimerControlsViewModel(stores: stores, timer: timer, time: time, calendar: scheduleCalendar)
        try await stores.tags.insert(tag)
    }

    var session: ActiveSession? {
        get async throws { try await stores.activeSession.load() }
    }

    var entries: [TimeEntry] {
        get async throws {
            try await stores.entries.entries(overlapping: DateInterval(start: december(1), end: december(30)))
        }
    }
}

extension TimerQuestion.Kind {
    /// The lunch question's pause and worked time, or `nil` for another question.
    var lunch: (pause: Pause, worked: Duration)? {
        if case .lunch(let pause, let worked) = self { (pause, worked) } else { nil }
    }
}

@Suite("TimerControls (spec tracker criteria 1–3, 9, 10)", .timeLimit(.minutes(1)))
@MainActor
struct TimerControlsViewModelTests {
    @Test("Return and Space start with the typed title and tags; Space then pauses and resumes")
    func startAndToggle() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        var states: [TimerState] = []
        model.onStateChange = { states.append($0) }
        #expect(model.state == .idle)
        model.setTitle("Deep work")
        await model.toggleTag(harness.tag.id)

        await model.submitTitle()

        #expect(model.state == .running)
        #expect(try await harness.session?.title == "Deep work")
        #expect(try await harness.session?.tagIDs == [harness.tag.id])
        harness.time.now = december(7, 9)
        #expect(model.activeDuration(at: model.now) == .hours(1))
        await model.toggle()
        #expect(model.state == .paused)
        await model.toggle()
        #expect(model.state == .running)
        #expect(states == [.running, .paused, .running])
        await model.start()
        #expect(try await harness.entries.isEmpty)
    }

    @Test("A typed title is saved by Return, a tag click or the next command, not by each keystroke")
    func title() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        await model.start()
        model.setTitle("Typed")
        #expect(try await harness.session?.title == "Work", "started blank: the default title (schedule D24)")
        await model.submitTitle()
        #expect(try await harness.session?.title == "Typed")

        model.setTitle(String(repeating: "x", count: 600))
        #expect(model.title.count == 500)
        model.setTitle("Before pause")
        await model.toggle()
        #expect(try await harness.session?.title == "Before pause")
        model.setTitle("With tag")
        await model.toggleTag(harness.tag.id)
        #expect(try await harness.session?.title == "With tag")
        await model.toggleTag(harness.tag.id)
        #expect(try await harness.session?.tagIDs == [])
    }

    @Test("Outside changes show up, unless the user is typing; a new session replaces the field")
    func following() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        let running = Task { await model.run() }
        defer { running.cancel() }
        _ = try await harness.timer.start(SessionDraft(title: "From the menu bar"))
        await eventually { model.title == "From the menu bar" && model.tags == [harness.tag] }

        _ = try await harness.timer.updateDraft(SessionDraft(title: "Renamed"))
        await eventually { model.title == "Renamed" }
        model.setTitle("Mine")
        _ = try await harness.timer.updateDraft(SessionDraft(title: "Theirs"))
        await eventually { model.session?.title == "Theirs" }
        #expect(model.title == "Mine")

        harness.time.now = december(7, 9)
        _ = try await harness.timer.start(SessionDraft(title: "Next"))
        await eventually { model.title == "Next" }
        await model.flushTitle()
        #expect(try await harness.session?.title == "Next")
    }

    @Test("Text typed for a session that has ended is not written to its successor")
    func staleTitle() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        await model.start()
        model.setTitle("For the first")
        harness.time.now = december(7, 9)
        _ = try await harness.timer.start(SessionDraft(title: "Second"))

        await model.flushTitle()

        #expect(try await harness.session?.title == "Second")
        #expect(model.failure == "This session has already ended.")
    }

    @Test("A long session without a break asks about lunch; each answer does what it says (criterion 3)")
    func lunch() async throws {
        for (answer, minutes) in [(TimerQuestion.Answer.deduct, 315), (.keepFullTime, 360), (.cancel, nil)] {
            let harness = try await TimerControlsHarness()
            let model = harness.model
            await model.start()
            harness.time.now = december(7, 14)

            await model.requestLog()

            let question = try #require(model.question)
            let (lunch, worked) = try #require(question.kind.lunch)
            #expect(lunch.startedAt == december(7, 12) && lunch.duration == .minutes(45) && worked == .hours(6))
            #expect(question.answers == [.deduct, .keepFullTime, .cancel])
            await model.answer(answer, to: question)
            #expect(model.question == nil)
            #expect(try await harness.entries.first?.activeDuration == minutes.map { .minutes($0) })
            #expect(model.state == (minutes == nil ? .running : .idle))
        }
    }

    @Test("With a 45 minute break, or automation off, Log Entry commits at once")
    func noLunchQuestion() async throws {
        let paused = try await TimerControlsHarness()
        await paused.model.start()
        _ = try await paused.timer.removeIdle(from: december(7, 8), until: december(7, 8))
        paused.time.now = december(7, 10)
        await paused.model.toggle()
        paused.time.now = december(7, 10, 45)
        await paused.model.toggle()
        paused.time.now = december(7, 15)
        await paused.model.requestLog()
        #expect(paused.model.question == nil)
        #expect(try await paused.entries.count == 1)

        let off = try await TimerControlsHarness()
        var settings = ScheduleDefaults.settings
        settings.automation.isEnabled = false
        try await ScheduleRepository.save(settings, to: off.stores.settings)
        await off.model.start()
        off.time.now = december(7, 15)
        await off.model.requestLog()
        #expect(off.model.question == nil)
        #expect(off.model.state == .idle)
    }

    @Test("Auto-deduct logs with the deduction and asks nothing; the lunch switch off logs in full (schedule D34)")
    func automaticLunch() async throws {
        for (mode, isEnabled, minutes) in [(LunchMode.automatic, true, 315), (.ask, false, 360)] {
            let harness = try await TimerControlsHarness()
            var settings = ScheduleDefaults.settings
            settings.automation.lunch.mode = mode
            settings.automation.lunch.isEnabled = isEnabled
            try await ScheduleRepository.save(settings, to: harness.stores.settings)
            await harness.model.start()
            harness.time.now = december(7, 14)

            await harness.model.requestLog()

            #expect(harness.model.question == nil)
            #expect(try await harness.entries.first?.activeDuration == .minutes(minutes))
            #expect(harness.model.state == .idle)
        }
    }

    @Test("A session too short to keep offers Discard")
    func tooShort() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        await model.start()
        await model.requestLog()
        let question = try #require(model.question)
        #expect(question.kind == .tooShort)
        #expect(question.answers == [.discard, .cancel])

        await model.answer(.discard, to: question)

        #expect(try await harness.session == nil)
        #expect(try await harness.entries.isEmpty)
        #expect(model.state == .idle)
    }

    @Test("Discard asks first, and an answer for an ended session changes nothing (D19)")
    func discardAndStaleAnswer() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        model.requestDiscard()
        #expect(model.question == nil)
        await model.start()
        model.requestDiscard()
        let question = try #require(model.question)
        #expect(question.kind == .discard)

        harness.time.now = december(7, 9)
        _ = try await harness.timer.start(SessionDraft(title: "Next"))
        await model.answer(.discard, to: question)

        #expect(try await harness.session?.title == "Next")
        #expect(model.failure != nil)
        model.apply(try await harness.session)
        model.requestDiscard()
        #expect(model.question != nil)
        model.apply(nil)
        #expect(model.question == nil)
    }

    @Test("Resume continues a past entry and keeps the running session as an entry (criterion 9)")
    func resume() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        let past = TimeEntry(
            title: "Review", startedAt: december(7, 6), endedAt: december(7, 7), activeDuration: .hours(1),
            tagIDs: [harness.tag.id])
        try await harness.stores.entries.insert(past)
        model.setTitle("Running")
        await model.start()
        harness.time.now = december(7, 9)

        await model.resume(entry: past)

        #expect(try await harness.session?.title == "Review")
        #expect(try await harness.session?.tagIDs == [harness.tag.id])
        #expect(try await harness.entries.map(\.title).sorted() == ["Review", "Running"])
        #expect(model.title == "Review")
    }

    @Test("A failing store is reported and nothing is claimed")
    func failure() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        await model.toggleTag(UUID())
        await model.start()
        #expect(model.state == .idle)
        #expect(model.failure?.hasPrefix("The timer didn't change") == true)
    }

    @Test("A failed observation is reported and followed again after a pause")
    func resubscribes() async throws {
        let (stores, flaky) = InMemoryStores().withFlakySession()
        let time = ManualTimeSource(december(7, 8))
        let timer = TimerService(activeSession: stores.activeSession, time: time)
        let alarm = Alarm()
        let model = TimerControlsViewModel(
            stores: stores, timer: timer, time: time, calendar: scheduleCalendar, sleep: alarm.sleep)
        let running = Task { await model.run() }
        defer {
            running.cancel()
            alarm.ring()
        }
        await eventually { alarm.requested == [Resubscription.retryDelay] }
        #expect(model.failure != nil)
        alarm.ring()
        await eventually { flaky.observationCount == 2 }
        _ = try await timer.start(SessionDraft(title: "Back"))
        await eventually { model.session?.title == "Back" }
    }
}

@Suite("TimerControls: the start nudge (spec session-start-edit D5)", .timeLimit(.minutes(1)))
@MainActor
struct StartNudgeTests {
    @Test("Earlier moves the start, keeps a typed title and lets the screen follow the session")
    func earlier() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        await model.start()
        harness.time.now = december(7, 8, 12)
        model.setTitle("Typed before the nudge")

        await model.moveStart(by: .minutes(-10))

        let stored = try #require(try await harness.session)
        #expect(stored.firstStartedAt == december(7, 7, 50))
        #expect(stored.title == "Typed before the nudge")
        #expect(model.session == stored)
        #expect(model.title == "Typed before the nudge")
        #expect(model.activeDuration(at: model.now) == .minutes(22))
    }

    @Test("A nudge past now or past the open pause is not offered, and does nothing when forced")
    func limits() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        await model.start()
        harness.time.now = december(7, 8, 3)
        #expect(model.canMoveStart(by: .minutes(-30)))
        #expect(!model.canMoveStart(by: .minutes(5)))

        await model.moveStart(by: .minutes(5))

        #expect(try await harness.session?.firstStartedAt == december(7, 8))

        await model.toggle()
        harness.time.now = december(7, 8, 20)
        #expect(!model.canMoveStart(by: .minutes(5)), "the start must stay before the open pause")
    }

    @Test("Moving over a committed entry counts it, and the count is kept in sync")
    func overlap() async throws {
        let harness = try await TimerControlsHarness()
        let model = harness.model
        try await harness.stores.entries.insert(
            ManualEntry.entry(
                title: "Earlier", startedAt: december(7, 7, 30), endedAt: december(7, 7, 55), tagIDs: [], notes: nil))
        await model.start()
        harness.time.now = december(7, 8, 30)
        await model.refreshOverlap()
        #expect(model.overlapCount == 0)

        await model.moveStart(by: .minutes(-30))
        await model.refreshOverlap()

        #expect(model.overlapCount == 1)
        #expect(model.overlapFirst?.title == "Earlier")
    }
}
