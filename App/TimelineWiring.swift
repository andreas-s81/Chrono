import ChronoCore
import ChronoFeatures
import Foundation

/// The timeline module's view model, built once at launch (spec timeline).
@MainActor
enum TimelineWiring {
    /// One instance, so the view, the selected day and an open sheet survive switching screens.
    static func make(
        stores: Stores, tracker: TrackerDependencies, calendar: Calendar, defaults: UserDefaults
    ) -> TimelineViewModel {
        let timeline = TimelineViewModel(
            stores: stores, controls: tracker.controls,
            targets: DailyTargetService(stores: stores, calendar: calendar), calendar: calendar, defaults: defaults)
        // While the timeline's sheet is open, ⌘N, ⌥T and ⌘↩ do nothing (D21).
        tracker.screen.otherEditorIsOpen = { [weak timeline] in timeline?.isEditorOpen ?? false }
        return timeline
    }
}
