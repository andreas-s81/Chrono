import ChronoCore
import Foundation
import Synchronization
import Testing

private struct Rig {
    let stores = InMemoryStores().stores
    let reminders = FakeReminderCenter(authorization: .authorized)
    let idle = FakeIdleSource()
    let source = FakeHolidaySource()
    let days = ManualDayChangeSource()
    let time = ManualTimeSource(monday(9))
    /// The idle loop takes a turn only when the test steps it, so the clock and the idle time it reads always agree.
    let pace = ManualSleep()
    let timer: TimerService
    let access: NotificationAccess
    let automation: ScheduleAutomation

    init(stopHandler: (any IdleStopHandler)? = nil) {
        timer = TimerService(activeSession: stores.activeSession, time: time)
        access = NotificationAccess(center: reminders)
        automation = ScheduleAutomation(
            stores: stores, timer: timer, reminders: reminders, idle: idle,
            sync: HolidaySync(source: source, stores: stores, time: time, calendar: berlin), days: days, time: time,
            calendar: berlin, access: access, stopHandler: stopHandler,
            sleep: { [pace] in try await pace.sleep(for: $0) })
    }

    /// Runs the automation and starts a session at 09:00; returns with the idle loop asleep after its first turn.
    func started() async throws -> Task<Void, Never> {
        let running = Task { await automation.run() }
        await eventually { idle.listenerCount == 1 && reminders.listenerCount == 1 }
        _ = try await timer.start(SessionDraft(title: "Focus"))
        await pace.untilAsleep()
        return running
    }

    /// One turn of the idle loop: it reads the clock and the idle time the test has set, and any question it asks is
    /// shown by the time this returns.
    func polled() async {
        await pace.step()
    }

    /// Sends a wake from sleep and returns once it was handled: handling it is the only read while the loop sleeps.
    func woke(at date: Date) async {
        let reads = idle.readCount
        idle.send(.didWake(date))
        await eventually { idle.readCount > reads }
    }

    /// No input from `from` on; the clock moves to `now`.
    func away(from: Date, now: Date) async {
        await pace.untilAsleep()
        time.now = now
        idle.setIdle(.between(from, now))
        await polled()
    }

    /// Input came back at `returned`; the clock stands at `now`.
    func back(at returned: Date, now: Date? = nil) async {
        await pace.untilAsleep()
        time.now = now ?? returned
        idle.setIdle(.between(returned, now ?? returned))
        await polled()
    }

    func question() async -> IdlePrompt? {
        await eventually { !reminders.shownPrompts.isEmpty }
        return reminders.shownPrompts.last
    }

    func session() async throws -> ActiveSession? {
        try await stores.activeSession.load()
    }

    /// The 11:00–11:32 absence of criterion 7.
    func awayAndBack() async {
        await away(from: monday(11), now: monday(11, 30))
        await back(at: monday(11, 32))
    }
}

@Suite("ScheduleAutomation: reminders (criterion 6)", .timeLimit(.minutes(1)))
struct ScheduleAutomationReminderTests {
    @Test("Reminders follow start, pause, resume, a save and commit")
    func replanning() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await eventually { rig.reminders.planned.first?.fireAt == monday(9, 50) }

        rig.time.now = monday(9, 30)
        _ = try await rig.timer.pause()
        await eventually { rig.reminders.planned.isEmpty }
        rig.time.now = monday(9, 40)
        _ = try await rig.timer.resume()
        await eventually { rig.reminders.planned.first?.fireAt == monday(10, 30) }

        var changed = ScheduleDefaults.settings
        changed.automation.rhythm = .pomodoro
        try await ScheduleRepository.save(changed, to: rig.stores.settings)
        await eventually { rig.reminders.planned.first?.fireAt == monday(10, 5) }

        _ = try await rig.timer.commit()
        await eventually { rig.reminders.planned.isEmpty }
        await eventually { await !rig.automation.isPolling }
    }

    @Test("Permission given anywhere, in a card or in System Settings, sends the plan again (automation D4)")
    func replan() async throws {
        let rig = Rig()
        rig.reminders.setAuthorization(.denied)
        await rig.access.refresh()
        let running = try await rig.started()
        defer { running.cancel() }
        await eventually { !rig.reminders.planned.isEmpty }
        let count = rig.reminders.replaceCount

        rig.reminders.setAuthorization(.authorized)
        await rig.access.refresh()

        await eventually { rig.reminders.replaceCount == count + 1 }
    }

    @Test("Nothing polls without a running session (criterion 12)")
    func nothingWakes() async throws {
        let rig = Rig()
        let running = Task { await rig.automation.run() }
        defer { running.cancel() }
        // The first plan comes at the end of the reaction to the session and the settings: polling was decided.
        await eventually { rig.reminders.replaceCount > 0 }
        #expect(rig.idle.readCount == 0)
        #expect(rig.pace.sleepCount == 0)
        #expect(await !rig.automation.isPolling)
    }

    @Test("With automation off a running session is neither polled nor reminded (criterion 12)")
    func automationOff() async throws {
        let rig = Rig()
        var off = ScheduleDefaults.settings
        off.automation.isEnabled = false
        try await ScheduleRepository.save(off, to: rig.stores.settings)
        _ = try await rig.timer.start(SessionDraft())
        let running = Task { await rig.automation.run() }
        defer { running.cancel() }
        // The first plan comes at the end of the reaction to the running session and the settings.
        await eventually { rig.reminders.replaceCount > 0 }

        #expect(rig.idle.readCount == 0)
        #expect(rig.pace.sleepCount == 0)
        #expect(rig.reminders.planned.isEmpty)
        #expect(await !rig.automation.isPolling)
    }

    @Test("The holiday check runs at launch and on a day change")
    func dailyCheck() async throws {
        let rig = Rig()
        var settings = ScheduleDefaults.settings
        settings.holidays.region = HolidayRegion(countryCode: "DE")
        try await ScheduleRepository.save(settings, to: rig.stores.settings)
        let running = Task { await rig.automation.run() }
        defer { running.cancel() }
        await eventually { rig.source.requests.count == 2 }

        rig.time.now = monday(9).addingTimeInterval(86_400 * 400)
        rig.days.send()
        await eventually { rig.source.requests.count == 4 }
    }
}

@Suite("ScheduleAutomation: a moved start (spec session-start-edit D3, D8)", .timeLimit(.minutes(1)))
struct ScheduleAutomationMovedStartTests {
    @Test("Reminders are planned again from the new start")
    func replans() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await eventually { rig.reminders.planned.first?.fireAt == monday(9, 50) }

        rig.time.now = monday(9, 20)
        _ = try await rig.timer.moveStart(to: monday(8, 50))

        await eventually { rig.reminders.planned.first?.fireAt == monday(9, 40) }
    }

    @Test("A question stays open when the start moves earlier, and its answer still applies")
    func earlierKeepsTheQuestion() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.awayAndBack()
        let question = try #require(await rig.question())

        _ = try await rig.timer.moveStart(to: monday(8, 50))
        await rig.automation.answer(IdleAnswer(promptID: question.id, choice: .removeIdle))

        let session = try #require(try await rig.session())
        #expect(session.firstStartedAt == monday(8, 50))
        #expect(session.pauses.map(\.kind) == [.idle])
    }

    @Test("A question is dropped when the start moves to after the idle time began")
    func laterDropsTheQuestion() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.awayAndBack()
        let question = try #require(await rig.question())
        var prompts = await rig.automation.prompts().makeAsyncIterator()
        #expect(await prompts.next() == .some(question))

        _ = try await rig.timer.moveStart(to: monday(11, 10))

        #expect(await prompts.next() == .some(nil))
        await rig.automation.answer(IdleAnswer(promptID: question.id, choice: .removeIdle))
        #expect(try await rig.session()?.pauses.isEmpty == true)
    }
}

@Suite("ScheduleAutomation: idle time (criterion 7)", .timeLimit(.minutes(1)))
struct ScheduleAutomationIdleTests {
    @Test("On return the user is asked about exactly the time away; Keep changes nothing")
    func keep() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.awayAndBack()
        let question = try #require(await rig.question())
        #expect(question.period == IdlePeriod(start: monday(11), end: monday(11, 32)))
        let before = try await rig.session()

        await rig.automation.answer(IdleAnswer(promptID: question.id, choice: .keep))
        await rig.automation.answer(IdleAnswer(promptID: question.id, choice: .removeIdle))

        #expect(try await rig.session() == before)
        #expect(rig.reminders.withdrawCount >= 2)
    }

    @Test("Remove Idle Time, answered late, removes only the time away")
    func removeIdle() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.awayAndBack()
        let question = try #require(await rig.question())

        rig.time.now = monday(11, 40)
        rig.reminders.send(IdleAnswer(promptID: question.id, choice: .removeIdle))

        await eventually { (try? await rig.session())?.pauses.count == 1 }
        let pause = try #require(try await rig.session()?.pauses.first)
        #expect(pause == Pause(id: pause.id, startedAt: monday(11), endedAt: monday(11, 32), kind: .idle))
    }

    @Test("Split Here commits the work before and starts again at the return")
    func split() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.awayAndBack()
        let question = try #require(await rig.question())

        rig.time.now = monday(11, 40)
        await rig.automation.answer(IdleAnswer(promptID: question.id, choice: .split))

        let day = DateInterval(start: monday(0), end: monday(23))
        let entry = try #require(try await rig.stores.entries.entries(overlapping: day).first)
        #expect(entry.startedAt == monday(9))
        #expect(entry.endedAt == monday(11))
        #expect(try await rig.session() == ActiveSession(title: "", firstStartedAt: monday(11, 32)))
    }

    @Test("A sleep past the threshold asks the same way")
    func sleep() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        rig.time.now = monday(12)
        rig.idle.send(.willSleep(monday(12)))
        rig.time.now = monday(12, 20)
        await rig.woke(at: monday(12, 20))

        let question = try #require(await rig.question())
        #expect(question.period == IdlePeriod(start: monday(12), end: monday(12, 20)))
    }

    @Test("A second absence before the answer widens the question")
    func merged() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.awayAndBack()
        let first = try #require(await rig.question())
        await rig.away(from: monday(11, 45), now: monday(11, 55))
        await rig.back(at: monday(12))

        #expect(rig.reminders.shownPrompts.count == 2)
        let second = try #require(rig.reminders.shownPrompts.last)
        #expect(second.period == IdlePeriod(start: monday(11), end: monday(12)))
        let before = try await rig.session()
        await rig.automation.answer(IdleAnswer(promptID: first.id, choice: .removeIdle))
        #expect(try await rig.session() == before)
    }

    @Test("Pausing drops the question; a session paused during the absence gets none")
    func paused() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.awayAndBack()
        let question = try #require(await rig.question())
        var prompts = await rig.automation.prompts().makeAsyncIterator()
        #expect(await prompts.next() == .some(question))

        _ = try await rig.timer.pause()
        #expect(await prompts.next() == .some(nil))
        await rig.automation.answer(IdleAnswer(promptID: question.id, choice: .split))
        #expect(try await rig.session()?.isRunning == false)
        await eventually { await !rig.automation.isPolling }

        _ = try await rig.timer.resume()
        await eventually { await rig.automation.isPolling }
        await rig.away(from: monday(13), now: monday(13, 10))
        _ = try await rig.timer.pause()
        await eventually { await !rig.automation.isPolling }
        // The loop is gone, so nothing reads this return.
        rig.idle.setIdle(.zero)
        #expect(!rig.pace.isOccupied)
        #expect(rig.reminders.shownPrompts.count == 1)
    }

    @Test("A pause forgets the absence being watched: after resuming, it asks nothing")
    func pauseForgetsIdle() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.away(from: monday(11), now: monday(11, 30))
        _ = try await rig.timer.pause()
        await eventually { await !rig.automation.isPolling }

        rig.time.now = monday(13)
        rig.idle.setIdle(.zero)
        _ = try await rig.timer.resume()
        await rig.polled()
        #expect(rig.reminders.shownPrompts.isEmpty)
    }

    @Test("Short absences ask nothing")
    func shortAbsence() async throws {
        let rig = Rig()
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.away(from: monday(11), now: monday(11, 4))
        await rig.back(at: monday(11, 4))
        rig.idle.send(.willSleep(monday(11, 5)))
        rig.time.now = monday(11, 7)
        await rig.woke(at: monday(11, 7))
        await rig.polled()

        #expect(rig.reminders.shownPrompts.isEmpty)
    }
}

/// Records the overnight Stops it is asked for.
private final class StopRecorder: IdleStopHandler {
    private let stops = Mutex<[(end: Date, session: Date)]>([])
    var calls: [(end: Date, session: Date)] { stops.withLock { $0 } }

    func stopAtIdle(_ end: Date, expecting: Date) async {
        stops.withLock { $0.append((end, expecting)) }
    }
}

@Suite("ScheduleAutomation: the overnight Stop (spec automation D6)", .timeLimit(.minutes(1)))
struct ScheduleAutomationOvernightTests {
    @Test("Away from 18:30 offers Stop, and Stop ends the session when you left")
    func evening() async throws {
        let stops = StopRecorder()
        let rig = Rig(stopHandler: stops)
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.away(from: monday(18, 30), now: monday(19))
        await rig.back(at: monday(19, 30))
        let question = try #require(await rig.question())
        #expect(question.offersStop)
        #expect(question.choices.first == .stop)
        await rig.automation.answer(IdleAnswer(promptID: question.id, choice: .stop))
        #expect(stops.calls.map(\.end) == [monday(18, 30)])
        #expect(stops.calls.map(\.session) == [monday(9)])
    }

    @Test("A sleep across midnight offers Stop")
    func overnight() async throws {
        let rig = Rig(stopHandler: StopRecorder())
        let running = try await rig.started()
        defer { running.cancel() }
        rig.time.now = monday(16)
        rig.idle.send(.willSleep(monday(16)))
        let morning = try #require(berlin.date(byAdding: .day, value: 1, to: monday(7)))
        rig.time.now = morning
        await rig.woke(at: morning)
        #expect(try #require(await rig.question()).offersStop)
    }

    @Test("Away during the day, or without a handler, Stop isn't offered and a Stop answer does nothing")
    func daytime() async throws {
        let stops = StopRecorder()
        let rig = Rig(stopHandler: stops)
        let running = try await rig.started()
        defer { running.cancel() }
        await rig.awayAndBack()
        let question = try #require(await rig.question())
        #expect(!question.offersStop)
        #expect(question.choices == [.keep, .removeIdle, .split])
        await rig.automation.answer(IdleAnswer(promptID: question.id, choice: .stop))
        #expect(stops.calls.isEmpty)

        let bare = Rig()
        let bareRunning = try await bare.started()
        defer { bareRunning.cancel() }
        await bare.away(from: monday(18, 30), now: monday(19))
        await bare.back(at: monday(19, 30))
        #expect(try #require(await bare.question()).offersStop == false)
    }

    @Test(
        "The rule: after the window's end plus 30 min, or across midnight",
        arguments: [
            (17, 59, 19, false), (18, 0, 19, true), (11, 0, 12, false),
        ])
    func rule(hour: Int, minute: Int, endHour: Int, offers: Bool) {
        let period = IdlePeriod(start: monday(hour, minute), end: monday(endHour))
        let window = ScheduleDefaults.settings.coreWindow
        #expect(IdleRules.offersStop(period, window: window, calendar: berlin) == offers)
        let tuesday = berlin.date(byAdding: .day, value: 1, to: monday(1)) ?? .distantFuture
        #expect(IdleRules.offersStop(IdlePeriod(start: monday(11), end: tuesday), window: window, calendar: berlin))
    }
}

@Suite("IdleTracker (spec schedule D10)")
struct IdleTrackerTests {
    @Test("Idle is noticed past the threshold and finished by the next input")
    func polling() {
        var tracker = IdleTracker()
        #expect(tracker.poll(idle: .minutes(4), at: monday(11, 4), threshold: .five) == nil)
        #expect(!tracker.isIdle)
        #expect(tracker.poll(idle: .minutes(6), at: monday(11, 6), threshold: .five) == nil)
        #expect(tracker.isIdle)
        #expect(tracker.poll(idle: .minutes(20), at: monday(11, 20), threshold: .five) == nil)
        let period = tracker.poll(idle: .zero, at: monday(11, 30), threshold: .five)
        #expect(period == IdlePeriod(start: monday(11), end: monday(11, 30)))
        #expect(!tracker.isIdle)
    }

    @Test("A newer input within the one-second jitter doesn't end the idle stretch; a later one does")
    func jitter() {
        var tracker = IdleTracker()
        _ = tracker.poll(idle: .minutes(6), at: monday(11, 6), threshold: .five)
        let start = monday(11)
        let half = Duration.minutes(20) - .milliseconds(500)
        #expect(tracker.poll(idle: half, at: monday(11, 20), threshold: .five) == nil)
        #expect(tracker.poll(idle: .minutes(20) - .seconds(1), at: monday(11, 20), threshold: .five) == nil)
        #expect(tracker.isIdle)
        let period = tracker.poll(idle: .minutes(20) - .seconds(2), at: monday(11, 20), threshold: .five)
        #expect(period == IdlePeriod(start: start, end: start.addingTimeInterval(2)))
    }

    @Test("Waking measures from the earlier of last input and sleep start")
    func waking() {
        var tracker = IdleTracker()
        #expect(tracker.didWake(at: monday(12), idle: .zero, threshold: .five) == nil)
        tracker.willSleep(at: monday(12))
        #expect(
            tracker.didWake(at: monday(12, 20), idle: .minutes(23), threshold: .five)
                == IdlePeriod(start: monday(11, 57), end: monday(12, 20)))
        tracker.willSleep(at: monday(13))
        tracker.reset()
        #expect(tracker.didWake(at: monday(13, 20), idle: .zero, threshold: .five) == nil)
    }
}
