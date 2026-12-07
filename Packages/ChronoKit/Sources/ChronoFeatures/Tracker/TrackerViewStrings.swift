import ChronoCore
import Foundation

/// The words of the tracker's screen and editor (NFR MN5).
enum TrackerViewStrings {
    static var hours: String { SharedStrings.hoursUnit }
    static func sessionStarted(_ time: String) -> String {
        String(localized: "Session started \(time)", bundle: .module)
    }
    static var clearTitle: String { String(localized: "Clear title", bundle: .module) }
    static var addTag: String { String(localized: "Tag", bundle: .module) }
    static var addTagLabel: String { String(localized: "Add or remove tags", bundle: .module) }
    static var tags: String { String(localized: "Tags", bundle: .module) }
    static var searchTags: String { String(localized: "Search tags", bundle: .module) }
    static var noTags: String { String(localized: "No tag matches.", bundle: .module) }
    static var sessionActions: String { String(localized: "Session actions", bundle: .module) }
    static var editSession: String { String(localized: "Edit Session", bundle: .module) }
    static var discardSession: String { String(localized: "Discard Session", bundle: .module) }

    static var loggedToday: String { String(localized: "Logged Today", bundle: .module) }
    static func ofTarget(_ target: String) -> String { SharedStrings.of(target) }
    static func pace(_ delta: String) -> String { String(localized: "\(delta) vs yesterday pace", bundle: .module) }
    static var noPace: String { String(localized: "Nothing by this time yesterday", bundle: .module) }
    static var workSessions: String { String(localized: "Work Sessions", bundle: .module) }
    static var completed: String { String(localized: "completed", bundle: .module) }
    static func average(_ duration: String) -> String { String(localized: "Avg \(duration)", bundle: .module) }
    static var dailyTarget: String { String(localized: "Daily Target", bundle: .module) }
    static func remaining(_ time: String, goal: String) -> String {
        String(localized: "\(time) remaining for \(goal) goal", bundle: .module)
    }
    static func past(_ time: String, goal: String) -> String {
        String(localized: "\(time) past your \(goal) goal", bundle: .module)
    }
    static var noTargetToday: String { String(localized: "No target today", bundle: .module) }
    static var noValue: String { SharedStrings.noValue }
    static var percent: String { String(localized: "%", bundle: .module) }

    static var timeline: String { String(localized: "Today's Timeline", bundle: .module) }
    static var all: String { String(localized: "All", bundle: .module) }
    static var openExport: String { String(localized: "Open Backup & Export from the log", bundle: .module) }
    static var morning: String { String(localized: "Morning Block", bundle: .module) }
    static var afternoon: String { String(localized: "Afternoon Block", bundle: .module) }
    static var evening: String { String(localized: "Evening Block", bundle: .module) }
    static func subtotal(_ duration: String) -> String { String(localized: "Subtotal: \(duration)", bundle: .module) }
    static var present: String { String(localized: "Present", bundle: .module) }
    static var inProgress: String { String(localized: "In Progress", bundle: .module) }
    static var paused: String { String(localized: "Paused", bundle: .module) }
    static func range(_ start: String, _ end: String) -> String {
        String(localized: "\(start) – \(end)", bundle: .module)
    }
    static var untitled: String { String(localized: "No title", bundle: .module) }
    static var resumeEntry: String { String(localized: "Resume Entry", bundle: .module) }
    static var editEntry: String { String(localized: "Edit Entry", bundle: .module) }
    static var moreActions: String { String(localized: "More Options", bundle: .module) }
    static var deleteEntry: String { String(localized: "Delete Entry", bundle: .module) }
    static var deleteTitle: String { String(localized: "Delete this entry?", bundle: .module) }
    static func deleteMessage(_ duration: String) -> String {
        String(localized: "Its \(duration) of tracked time will be gone. This can't be undone.", bundle: .module)
    }
    static var emptyTitle: String { String(localized: "Nothing logged today", bundle: .module) }
    static var emptyMessage: String { String(localized: "Press Space to start the timer.", bundle: .module) }
    static var toggleHint: String { String(localized: "Toggle timer", bundle: .module) }
    static var logHint: String { String(localized: "Log session", bundle: .module) }
    static var newEntryHint: String { String(localized: "New entry", bundle: .module) }

    static var newEntry: String { String(localized: "New Manual Entry", bundle: .module) }
    static var currentSession: String { String(localized: "Edit Current Session", bundle: .module) }
    static var activity: String { String(localized: "Activity Description", bundle: .module) }
    static func overlapWarning(_ count: Int) -> String {
        String(
            localized: "Entries overlapped: \(count). They will be cut or removed when you log this session.",
            bundle: .module)
    }
    static func overlapFirst(_ title: String, day: String, times: String) -> String {
        String(localized: "The first is \(title), \(day), \(times).", bundle: .module)
    }
    static func loggedElsewhere(_ day: String, _ times: String, _ duration: String) -> String {
        String(
            localized:
                "Logged on \(day), \(times) (\(duration)). Today's log lists only entries that start today; the Timeline shows it.",
            bundle: .module)
    }
    static func startEarlier(_ minutes: Int) -> String {
        String(localized: "Earlier by \(minutes) min", bundle: .module)
    }
    static func startLater(_ minutes: Int) -> String {
        String(localized: "Later by \(minutes) min", bundle: .module)
    }
    static var setExactStart: String { String(localized: "Set exact time…", bundle: .module) }
    static var changeStart: String { String(localized: "Change the start", bundle: .module) }
    static var date: String { String(localized: "Date", bundle: .module) }
    static var startTime: String { String(localized: "Start Time", bundle: .module) }
    /// Beside an end time on the day after the start.
    static var nextDay: String { String(localized: "+1 day", bundle: .module) }
    static var endsNextDay: String { String(localized: "Ends the next day", bundle: .module) }
    static var endTime: String { String(localized: "End Time", bundle: .module) }
    static var notes: String { String(localized: "Notes", bundle: .module) }
    static var pauses: String { String(localized: "Pauses", bundle: .module) }
    static var addPause: String { String(localized: "Add Pause", bundle: .module) }
    static var removePause: String { String(localized: "Remove Pause", bundle: .module) }
    static var pauseStart: String { String(localized: "Pause start", bundle: .module) }
    static var pauseEnd: String { String(localized: "Pause end", bundle: .module) }
    static var idlePause: String { String(localized: "Idle", bundle: .module) }
    static var manualPause: String { SharedStrings.manual }
    static func activeTime(_ duration: String) -> String {
        String(localized: "Active time \(duration)", bundle: .module)
    }
    static var createEntry: String { String(localized: "Create Entry", bundle: .module) }
    static var saveEntry: String { String(localized: "Save Entry", bundle: .module) }
}
