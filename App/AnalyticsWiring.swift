import AppKit
import ChronoCore
import ChronoFeatures
import Foundation

/// The analytics module's view model, built once at launch (spec analytics).
@MainActor
enum AnalyticsWiring {
    /// One instance, so the chosen range survives switching screens.
    static func make(
        stores: Stores, days: any DayChangeSource, time: any TimeSource, calendar: Calendar
    ) -> AnalyticsViewModel {
        AnalyticsViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: calendar), days: days, time: time,
            calendar: calendar)
    }

    /// "Copy Raw JSON" (spec analytics D12): the report's JSON replaces the pasteboard's text.
    static func copyToPasteboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
