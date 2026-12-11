import ChronoCore
import Foundation
import Testing

/// `NudgeAutomation` on fakes, Monday 2026-12-07 in Berlin (default schedule: Mon–Fri, core window 09:00–17:30).
private struct NudgeRig {
    let stores = InMemoryStores().stores
    let nudges = FakeNudgeCenter()
    let returns = ManualSessionEventSource()
    let days = ManualDayChangeSource()
    let time = ManualTimeSource(monday(8, 30))
    let reminders = FakeReminderCenter(authorization: .authorized)
    let access: NotificationAccess
    let timer: TimerService
    let commands: AutomationCommands
    let automation: NudgeAutomation

    init() {
        access = NotificationAccess(center: reminders)
        timer = TimerService(activeSession: stores.activeSession, time: time)
        commands = AutomationCommands(
            stores: stores, timer: timer, time: time, calendar: berlin, builtInTitle: "Work",
            askAboutLunch: { _ in })
        automation = NudgeAutomation(
            sources: .init(
                stores: stores, commands: commands, nudges: nudges, returns: returns, days: days, time: time,
                calendar: berlin, access: access))
    }

    func session() async throws -> ActiveSession? {
        try await stores.activeSession.load()
    }

    /// Runs the automation and waits until it listens to everything and has checked the launch.
    func running() async -> Task<Void, Never> {
        let task = Task { await automation.run() }
        await eventually { returns.subscriberCount == 1 && days.subscriberCount == 1 && nudges.listenerCount == 1 }
        return task
    }
}

@Suite("NudgeAutomation: morning (spec automation D2, D3)", .timeLimit(.minutes(1)))
struct NudgeAutomationMorningTests {
    @Test("The first return on a workday morning nudges once; a second return, or a relaunch, does not")
    func oncePerDay() async throws {
        let rig = NudgeRig()
        await rig.automation.cameBack(at: monday(8, 30))
        await rig.automation.cameBack(at: monday(8, 45))
        #expect(rig.nudges.morningShownCount == 1)
        #expect(try await rig.stores.settings.value(DayKey.self, for: .morningNudgeShown) == day(12, 7))

        let relaunched = NudgeAutomation(
            sources: .init(
                stores: rig.stores, commands: rig.commands, nudges: rig.nudges, returns: rig.returns, days: rig.days,
                time: rig.time, calendar: berlin, access: rig.access))
        await relaunched.cameBack(at: monday(9))
        #expect(rig.nudges.morningShownCount == 1)
    }

    @Test("No nudge with a session, with an entry today, on a day off, or with the switch off")
    func conditions() async throws {
        let running = NudgeRig()
        _ = try await running.timer.start(SessionDraft(title: "Early"))
        await running.automation.cameBack(at: monday(8, 30))
        #expect(running.nudges.morningShownCount == 0)

        let logged = NudgeRig()
        try await logged.stores.entries.insert(
            TimeEntry(title: "Early", startedAt: monday(6), endedAt: monday(7), activeDuration: .hours(1)))
        await logged.automation.cameBack(at: monday(8, 30))
        #expect(logged.nudges.morningShownCount == 0)

        let vacation = NudgeRig()
        try await vacation.stores.daysOff.setDaysOff(.vacation, for: [day(12, 7)])
        await vacation.automation.cameBack(at: monday(8, 30))
        #expect(vacation.nudges.morningShownCount == 0)

        let off = NudgeRig()
        try await off.stores.settings.setValue(NudgeSettings(morning: false, evening: true), for: .automationNudges)
        await off.automation.cameBack(at: monday(8, 30))
        #expect(off.nudges.morningShownCount == 0)
    }

    @Test("Start begins a default-titled session now; Not Today does nothing; Start after a session changes nothing")
    func answers() async throws {
        let rig = NudgeRig()
        await rig.automation.answer(.morningNotToday)
        #expect(try await rig.session() == nil)
        await rig.automation.answer(.morningStart)
        let started = try #require(try await rig.session())
        #expect(started.title == "Work")
        #expect(started.firstStartedAt == monday(8, 30))

        rig.time.now = monday(9)
        _ = try await rig.timer.updateDraft(SessionDraft(title: "Named"))
        await rig.automation.answer(.morningStart)
        #expect(try await rig.session()?.title == "Named")
    }

    @Test("Running: the launch counts as a return, unlocks arrive, answers arrive, and a start withdraws the nudge")
    func runLoop() async throws {
        let rig = NudgeRig()
        let task = await rig.running()
        await eventually { rig.nudges.morningShownCount == 1 }
        rig.nudges.send(.morningStart)
        await eventually { (try? await rig.session()) != nil }
        await eventually { rig.nudges.morningWithdrawnCount == 1 }
        task.cancel()
    }
}

@Suite("NudgeAutomation: evening (spec automation D5)", .timeLimit(.minutes(1)))
struct NudgeAutomationEveningTests {
    @Test("A running session plans the evening nudge; stopping it cancels the plan")
    func plan() async throws {
        let rig = NudgeRig()
        let task = await rig.running()
        _ = try await rig.timer.start(SessionDraft(title: "Review"))
        await eventually { rig.nudges.evening?.fireAt == monday(18) }
        rig.time.now = monday(10)
        _ = try await rig.timer.commit()
        await eventually { rig.nudges.evening == nil && rig.nudges.eveningReplaceCount >= 2 }
        task.cancel()
    }

    @Test("Turning the switch off cancels the plan, and an unreadable value means on")
    func switchOff() async throws {
        let rig = NudgeRig()
        let task = await rig.running()
        _ = try await rig.timer.start(SessionDraft(title: "Review"))
        await eventually { rig.nudges.evening != nil }
        try await rig.stores.settings.setValue(NudgeSettings(morning: true, evening: false), for: .automationNudges)
        await eventually { rig.nudges.evening == nil }
        try await rig.stores.settings.setValue("broken", for: .automationNudges)
        await eventually { rig.nudges.evening != nil }
        task.cancel()
    }

    @Test("Stop logs the session it was about; Keep Running cancels the nudge for that session today")
    func answers() async throws {
        let rig = NudgeRig()
        let started = try await rig.timer.start(SessionDraft(title: "Review"))
        let task = await rig.running()
        await eventually { rig.nudges.evening != nil }

        await rig.automation.answer(.eveningKeepRunning(session: started.firstStartedAt))
        #expect(rig.nudges.evening == nil)

        // Before 5 h, so the lunch rule doesn't ask first.
        rig.time.now = monday(12)
        await rig.automation.answer(.eveningStop(session: monday(7)))
        #expect(try await rig.session() != nil, "a different session is left alone")
        await rig.automation.answer(.eveningStop(session: started.firstStartedAt))
        #expect(try await rig.session() == nil)
        task.cancel()
    }

    @Test("Permission given anywhere hands the evening nudge to the center again")
    func permissionArrives() async throws {
        let rig = NudgeRig()
        rig.reminders.setAuthorization(.denied)
        await rig.access.refresh()
        let task = await rig.running()
        _ = try await rig.timer.start(SessionDraft(title: "Review"))
        await eventually { rig.nudges.evening != nil }
        let before = rig.nudges.eveningReplaceCount
        rig.reminders.setAuthorization(.authorized)
        await rig.access.refresh()
        await eventually { rig.nudges.eveningReplaceCount > before }
        task.cancel()
    }

    @Test("A day change plans the next evening for a session still running")
    func dayChange() async throws {
        let rig = NudgeRig()
        let started = try await rig.timer.start(SessionDraft(title: "Long"))
        let task = await rig.running()
        await eventually { rig.nudges.evening != nil }
        await rig.automation.answer(.eveningKeepRunning(session: started.firstStartedAt))
        #expect(rig.nudges.evening == nil)
        rig.time.now = try #require(berlin.date(byAdding: .day, value: 1, to: monday(8)))
        rig.days.send()
        let tuesdayEvening = try #require(berlin.date(byAdding: .day, value: 1, to: monday(18)))
        await eventually { rig.nudges.evening?.fireAt == tuesdayEvening }
        task.cancel()
    }
}
