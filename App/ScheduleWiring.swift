import ChronoCore
import ChronoFeatures
import ChronoSystem
import Foundation

/// The schedule module's services and view models, built once at launch (spec schedule "Wiring").
struct ScheduleDependencies {
    let screen: ScheduleScreenViewModel
    /// The sidebar footer.
    let workTarget: WorkTargetViewModel
    /// The one overtime balance: the footer, the Schedule screen and Analytics read it (spec schedule D25).
    let overtime: OvertimeViewModel
    let idlePrompt: IdlePromptViewModel
    /// The app's one notification permission, shared with the automation module (spec automation D4).
    let access: NotificationAccess
    /// The notification delegate, which the automation module's nudge center takes its responses from; `nil` with
    /// fakes.
    let systemReminders: UserNotificationReminderCenter?
}

/// What the schedule module needs from the app.
struct ScheduleWiring {
    let stores: Stores
    let timer: TimerService
    let time: any TimeSource
    let days: any DayChangeSource
    let calendar: Calendar
    /// The overnight Stop (spec automation D6).
    let stopHandler: any IdleStopHandler
    /// An in-memory launch (UI tests) uses fakes: no network, no notifications, no permission prompt.
    let usesFakes: Bool

    @MainActor
    func make() -> ScheduleDependencies {
        let source: any HolidaySource = usesFakes ? FakeHolidaySource() : NagerHolidayClient()
        let systemReminders =
            usesFakes
            ? nil
            : UserNotificationReminderCenter.system(
                wording: ScheduleNotifications.wording(calendar: calendar), time: time)
        let reminders: any ReminderCenter = systemReminders ?? FakeReminderCenter()
        let access = NotificationAccess(center: reminders)
        let idle: any IdleSource = usesFakes ? FakeIdleSource() : SystemIdleSource(time: time)
        let sync = HolidaySync(source: source, stores: stores, time: time, calendar: calendar)
        let automation = ScheduleAutomation(
            stores: stores, timer: timer, reminders: reminders, idle: idle, sync: sync, days: days, time: time,
            calendar: calendar, access: access, stopHandler: stopHandler)
        let targets = DailyTargetService(stores: stores, calendar: calendar)
        // Analytics' months are the most any reader needs; the others read the total.
        let overtime = OvertimeViewModel(
            stores: stores, targets: targets, calendar: calendar, monthCount: AnalyticsLimits.overtimeMonths)
        Task { await overtime.run(days: days, time: time) }
        let screen = ScheduleScreenViewModel(
            stores: stores, sync: sync, access: access, overtime: overtime, time: time, calendar: calendar)
        let workTarget = WorkTargetViewModel(
            stores: stores, targets: targets, days: days, time: time, calendar: calendar, overtime: overtime)
        // Break reminders, idle detection and the daily holiday check, running for the app's lifetime.
        Task { await automation.run() }
        return ScheduleDependencies(
            screen: screen, workTarget: workTarget, overtime: overtime,
            idlePrompt: IdlePromptViewModel(automation: automation, calendar: calendar), access: access,
            systemReminders: systemReminders)
    }
}
