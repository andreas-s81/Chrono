import ChronoCore
import ChronoFeatures
import Foundation

/// The tracker module's view models, built once at launch (spec tracker "Wiring").
struct TrackerDependencies {
    /// The timer as menus, the sidebar dot and the screen see it.
    let controls: TimerControlsViewModel
    let screen: TrackerViewModel
    /// Follows the session and the tags for the app's lifetime, so commands work whatever screen is shown.
    let following: Task<Void, Never>
}

/// What the tracker module needs from the app.
struct TrackerWiring {
    let stores: Stores
    let timer: TimerService
    let time: any TimeSource
    let days: any DayChangeSource
    let calendar: Calendar

    @MainActor
    func make(shell: RootViewModel) -> TrackerDependencies {
        let controls = TimerControlsViewModel(stores: stores, timer: timer, time: time)
        let screen = TrackerViewModel(
            stores: stores, controls: controls,
            targets: DailyTargetService(stores: stores, calendar: calendar), days: days, calendar: calendar)
        TrackerCommands.register(on: shell, screen: screen)
        return TrackerDependencies(controls: controls, screen: screen, following: Task { await controls.run() })
    }

    /// For UI tests: a session that began `minutes` ago, in the in-memory store.
    static func seed(minutes: Int, stores: Stores, time: any TimeSource) {
        let start = time.now.addingTimeInterval((.zero - Duration.minutes(minutes)) / .seconds(1))
        Task {
            do {
                try await stores.activeSession.save(ActiveSession(title: "", firstStartedAt: start))
            } catch {
                LogCategory.tracker.logger.error("Seeding failed: \(String(describing: error), privacy: .private)")
            }
        }
    }
}
