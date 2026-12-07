import AppIntents
import ChronoCore
import ChronoFeatures
import ChronoSystem
import Foundation

/// The automation module's services, built once at launch (spec automation "Design").
struct AutomationDependencies {
    /// The one way intents, links and nudges reach the timer.
    let commands: AutomationCommands
    let links: AutomationLinks
    let nudges: any NudgeCenter
    /// The morning and evening nudges, running for the app's lifetime.
    let nudging: Task<Void, Never>
    /// The Nudges card on Schedule & Workweek.
    let card: NudgesCardViewModel
}

/// What the automation module needs from the app.
struct AutomationWiring {
    let stores: Stores
    let time: any TimeSource
    let days: any DayChangeSource
    let calendar: Calendar
    let schedule: ScheduleDependencies

    /// The commands, made before the schedule module: its idle question stops a session through them (D6). A lunch
    /// question opens the menu-bar panel (D7).
    @MainActor
    static func commands(
        stores: Stores, timer: TimerService, time: any TimeSource, menuBar: MenuBarModule
    ) -> AutomationCommands {
        AutomationCommands(
            stores: stores, timer: timer, time: time, askAboutLunch: { end in await menuBar.askToLog(endingAt: end) })
    }

    @MainActor
    func make(commands: AutomationCommands) -> AutomationDependencies {
        // An in-memory launch (UI tests) shows no notification (spec automation D15).
        let nudges: any NudgeCenter =
            schedule.systemReminders.map {
                UserNotificationNudgeCenter.system(
                    wording: AutomationNotifications.wording(), time: time, reminders: $0)
            } ?? FakeNudgeCenter()
        // Before any intent can run: Shortcuts may launch Chrono to run one (spec automation D9).
        AppDependencyManager.shared.add(dependency: IntentContext(commands: commands))
        let returns: any SessionEventSource =
            schedule.systemReminders == nil ? ManualSessionEventSource() : WorkspaceSessionEventSource(time: time)
        let automation = NudgeAutomation(
            sources: .init(
                stores: stores, commands: commands, nudges: nudges, returns: returns, days: days, time: time,
                calendar: calendar, access: schedule.access))
        let card = NudgesCardViewModel(store: stores.settings, access: schedule.access)
        return AutomationDependencies(
            commands: commands, links: AutomationLinks(commands: commands, nudges: nudges), nudges: nudges,
            nudging: Task { await automation.run() }, card: card)
    }
}
