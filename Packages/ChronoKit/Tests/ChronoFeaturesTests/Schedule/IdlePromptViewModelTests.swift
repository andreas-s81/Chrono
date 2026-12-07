import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

private let english = Locale(identifier: "en_GB")

@Suite("Idle question in the window (spec schedule D11)", .timeLimit(.minutes(1)))
@MainActor
struct IdlePromptViewModelTests {
    private let stores = InMemoryStores().stores
    private let time = ManualTimeSource(december(7, 9))
    private let idle = FakeIdleSource()
    private let reminders = FakeReminderCenter()
    /// The idle loop takes a turn only when the test steps it, so the clock and the idle time it reads always agree.
    private let pace = ManualSleep()

    private var prompt: IdlePrompt {
        IdlePrompt(period: IdlePeriod(start: december(7, 11), end: december(7, 11, 32)))
    }

    private func makeAutomation(timer: TimerService) -> ScheduleAutomation {
        ScheduleAutomation(
            stores: stores, timer: timer, reminders: reminders, idle: idle,
            sync: HolidaySync(source: FakeHolidaySource(), stores: stores, time: time, calendar: scheduleCalendar),
            days: ManualDayChangeSource(), time: time, calendar: scheduleCalendar,
            access: NotificationAccess(center: reminders), sleep: { [pace] in try await pace.sleep(for: $0) })
    }

    @Test("The question and its notification say how long and when")
    func wording() {
        let wording = ScheduleNotifications.wording(calendar: scheduleCalendar)

        #expect(
            ReminderStrings.message(prompt, calendar: scheduleCalendar, locale: english)
                == "You were away 32m (11:00–11:32).")
        #expect(wording.idlePrompt(prompt).title == "Welcome back")
        #expect(wording.breakReminder(BreakCycle(work: .minutes(50), rest: .minutes(10))).body.contains("break"))
        #expect(
            IdleChoice.allCases.map(wording.actionTitle) == [
                "Keep", "Remove Idle Time", "Split Here", "Stop When I Left",
            ])
    }

    @Test("After a night away the window's Stop names the time you left (spec automation D6)")
    func stopButton() {
        let automation = makeAutomation(timer: TimerService(activeSession: stores.activeSession, time: time))
        let model = IdlePromptViewModel(automation: automation, calendar: scheduleCalendar)
        let overnight = IdlePrompt(
            period: IdlePeriod(start: december(7, 18, 30), end: december(8, 7)), offersStop: true)
        #expect(
            overnight.choices.map { model.title($0, for: overnight, locale: english) } == [
                "Stop at 18:30", "Keep", "Remove Idle Time", "Split Here",
            ])
    }

    @Test("The alert shows the open question and answering it removes the time away")
    func answering() async throws {
        let timer = TimerService(activeSession: stores.activeSession, time: time)
        let automation = makeAutomation(timer: timer)
        let model = IdlePromptViewModel(automation: automation, calendar: scheduleCalendar)
        let running = Task { await automation.run() }
        let following = Task { await model.run() }
        defer {
            running.cancel()
            following.cancel()
        }
        await eventually { idle.listenerCount == 1 }
        #expect(model.message(locale: english).isEmpty)
        _ = try await timer.start(SessionDraft())
        await pace.untilAsleep()

        time.now = december(7, 11, 30)
        idle.setIdle(.minutes(30))
        await pace.step()
        time.now = december(7, 11, 32)
        idle.setIdle(.zero)
        await pace.step()
        await eventually { model.prompt != nil }
        let question = try #require(model.prompt)
        #expect(model.message(locale: english) == "You were away 32m (11:00–11:32).")

        await model.choose(.removeIdle, for: question)

        #expect(model.prompt == nil)
        #expect(try await stores.activeSession.load()?.pauses.map(\.kind) == [.idle])
    }
}
