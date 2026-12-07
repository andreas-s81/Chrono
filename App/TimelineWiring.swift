import ChronoCore
import ChronoFeatures
import Foundation

/// The timeline module's view model, built once at launch (spec timeline).
@MainActor
enum TimelineWiring {
    /// One instance, so the view, the selected day and an open sheet survive switching screens.
    static func make(
        stores: Stores, shell: RootViewModel, tracker: TrackerDependencies, days: any DayChangeSource,
        calendar: Calendar, defaults: UserDefaults
    ) -> TimelineViewModel {
        let timeline = TimelineViewModel(
            stores: stores, controls: tracker.controls,
            targets: DailyTargetService(stores: stores, calendar: calendar), calendar: calendar, defaults: defaults)
        // The day moves on at midnight even while the screen is hidden; the model lives as long as the app.
        Task { await timeline.followDays(days) }
        // While the timeline's sheet is open, ⌘N, ⌥T and ⌘↩ do nothing (D21).
        shell.addWindowHold { [weak timeline] in timeline?.isEditorOpen ?? false }
        return timeline
    }
}
