import ChronoCore
import Foundation

/// The words of the timeline (NFR MN5).
enum TimelineStrings {
    static func loadFailed(_ reason: String) -> String {
        String(localized: "Couldn't load the timeline: \(reason)", bundle: .module)
    }
    static func dayOffFailed(_ reason: String) -> String {
        String(localized: "Couldn't change the day off: \(reason)", bundle: .module)
    }
    static var markAs: String { String(localized: "Mark as", bundle: .module) }
    static var removeDayOff: String { String(localized: "Remove Day Off", bundle: .module) }
    static var markAnywayTitle: String { String(localized: "Mark this day anyway?", bundle: .module) }
    static var markDay: String { String(localized: "Mark Day", bundle: .module) }
    static func markAnywayMessage(_ entries: String) -> String {
        String(localized: "This day already has \(entries). Mark it anyway?", bundle: .module)
    }
    static func targetFailed(_ reason: String) -> String {
        String(localized: "Couldn't change the target: \(reason)", bundle: .module)
    }

    static var defaultWorkday: String { String(localized: "Default Workday", bundle: .module) }
    static var logDefaultWorkday: String { String(localized: "Log Default Workday", bundle: .module) }
    static func workdayDetail(_ range: String, _ active: String) -> String {
        String(localized: "\(range), \(active) of work", bundle: .module)
    }
    static func workdayUnavailable(_ refusal: DefaultWorkday.Refusal) -> String {
        switch refusal {
        case .future: String(localized: "This day hasn't begun.", bundle: .module)
        case .noTarget: String(localized: "This isn't a working day.", bundle: .module)
        case .dayOff(let kind): String(localized: "This day is marked as \(DayOffStrings.name(kind)).", bundle: .module)
        case .hasEntries: String(localized: "This day already has entries.", bundle: .module)
        case .timerRunning: String(localized: "A timer is running over this time.", bundle: .module)
        case .tooEarly: String(localized: "Too early", bundle: .module)
        }
    }
    static func overlapItem(_ title: String, _ range: String) -> String {
        SharedStrings.withDetail(title, range)
    }
    static func increase(_ amount: String) -> String {
        String(localized: "timeline.increase", defaultValue: "+\(amount)", bundle: .module)
    }
    static func decrease(_ amount: String) -> String {
        String(localized: "timeline.decrease", defaultValue: "−\(amount)", bundle: .module)
    }

    static func scope(_ scope: TimelineScope) -> String {
        switch scope {
        case .day: String(localized: "Day", bundle: .module)
        case .week: String(localized: "Week", bundle: .module)
        case .month: String(localized: "Month", bundle: .module)
        }
    }
    static var today: String { String(localized: "Today", bundle: .module) }
    static var previous: String { String(localized: "Previous", bundle: .module) }
    static var next: String { String(localized: "Next", bundle: .module) }
    static var add: String { String(localized: "Add", bundle: .module) }
    static var entryItem: String { String(localized: "Entry…", bundle: .module) }
    static var moreToAdd: String { String(localized: "More to add", bundle: .module) }
    /// The Add menu's day-off items (D24): "Vacation…".
    static func dayOffItem(_ kind: DayOffKind) -> String {
        switch kind {
        case .vacation: String(localized: "Vacation…", bundle: .module)
        case .sick: String(localized: "Sick day…", bundle: .module)
        case .timeOffInLieu: String(localized: "Time off in lieu…", bundle: .module)
        }
    }
    /// The Days Off card (D25): "Days Off · 2026".
    static func daysOffTitle(_ year: Int) -> String { DayOffStrings.joined(DayOffStrings.title, String(year)) }
    static func noDaysOff(_ year: Int) -> String {
        String(localized: "No days off in \(String(year))", bundle: .module)
    }
    static var showDay: String { String(localized: "Show this day", bundle: .module) }
    static var gridSize: String { String(localized: "Grid size", bundle: .module) }
    static var live: String { String(localized: "Live", bundle: .module) }
    static var logTime: String { String(localized: "Log Time", bundle: .module) }
    static var weekend: String { String(localized: "Wknd", bundle: .module) }
    static var allDay: String { String(localized: "all-day", bundle: .module) }
    static func publicHoliday(_ name: String) -> String {
        String(localized: "Public holiday: \(name)", bundle: .module)
    }
    static var showWeekend: String { String(localized: "Show Weekend", bundle: .module) }
    static var hideWeekend: String { String(localized: "Hide Weekend", bundle: .module) }
    static var overlapsAnother: String { String(localized: "Overlaps another entry", bundle: .module) }
    static func overlapsWith(_ names: String) -> String {
        String(localized: "Overlaps with \(names)", bundle: .module)
    }

    static var weeklyMetrics: String { String(localized: "Weekly Metrics", bundle: .module) }
    static func versusLastWeek(_ delta: String) -> String {
        String(localized: "\(delta) vs last week", bundle: .module)
    }
    static func averagePerDay(_ hours: String) -> String {
        String(localized: "Average per working day: \(hours)", bundle: .module)
    }
    static var hoursPerDay: String { String(localized: "Hours per day", bundle: .module) }
    /// "Monday, December 7: 4.5h logged", one day of the chart read aloud.
    static func spokenDayHours(_ day: String, _ hours: String) -> String {
        String(localized: "\(day): \(hours) logged", bundle: .module)
    }
    static var dailyBreakdown: String { String(localized: "Daily Breakdown", bundle: .module) }
    static var adjustKeys: String { "⌥±" }
    static var adjust: String { String(localized: "adjust target", bundle: .module) }
    static func lowerTarget(_ day: String) -> String {
        String(localized: "Lower the target of \(day)", bundle: .module)
    }
    static func raiseTarget(_ day: String) -> String {
        String(localized: "Raise the target of \(day)", bundle: .module)
    }
    static func resetTarget(_ day: String) -> String {
        String(localized: "Reset the target of \(day)", bundle: .module)
    }

    static var inspectHint: String { String(localized: "Click any block to inspect details", bundle: .module) }
    static var selectedEntry: String { String(localized: "Selected Entry", bundle: .module) }
    static var timeRange: String { String(localized: "Time Range", bundle: .module) }
    static var duration: String { String(localized: "Duration", bundle: .module) }
    static var duplicate: String { String(localized: "Duplicate", bundle: .module) }
    static var targetReached: String { String(localized: "Target reached", bundle: .module) }
}
