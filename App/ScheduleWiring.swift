import ChronoCore
import ChronoFeatures
import ChronoSystem
import Foundation

/// The schedule module's services and view models, built once at launch (spec schedule "Wiring").
struct ScheduleDependencies {
    let screen: ScheduleScreenViewModel
    /// The sidebar footer.
    let focusTarget: FocusTargetViewModel
    let idlePrompt: IdlePromptViewModel
    /// Break reminders, idle detection and the daily holiday check, running for the app's lifetime.
    let automation: Task<Void, Never>
}

/// What the schedule module needs from the app.
struct ScheduleWiring {
    let stores: Stores
    let timer: TimerService
    let time: any TimeSource
    let days: any DayChangeSource
    let calendar: Calendar
    /// An in-memory launch (UI tests) uses fakes: no network, no notifications, no permission prompt.
    let usesFakes: Bool

    @MainActor
    func make() -> ScheduleDependencies {
        let source: any HolidaySource = usesFakes ? FakeHolidaySource() : NagerHolidayClient()
        let reminders: any ReminderCenter =
            usesFakes
            ? FakeReminderCenter()
            : UserNotificationReminderCenter.system(
                wording: ScheduleNotifications.wording(calendar: calendar), time: time)
        let idle: any IdleSource = usesFakes ? FakeIdleSource() : SystemIdleSource(time: time)
        let sync = HolidaySync(source: source, stores: stores, time: time, calendar: calendar)
        let automation = ScheduleAutomation(
            stores: stores, timer: timer, reminders: reminders, idle: idle, sync: sync, days: days, time: time)
        let screen = ScheduleScreenViewModel(
            stores: stores, sync: sync, reminders: reminders, time: time, calendar: calendar,
            notificationsAllowed: { await automation.replan() })
        let focusTarget = FocusTargetViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: calendar), days: days, time: time,
            calendar: calendar)
        return ScheduleDependencies(
            screen: screen, focusTarget: focusTarget,
            idlePrompt: IdlePromptViewModel(automation: automation, calendar: calendar),
            automation: Task { await automation.run() })
    }
}
