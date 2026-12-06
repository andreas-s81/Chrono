import Foundation

/// The shell's user-facing text (NFR MN5), looked up in `ChronoFeatures/Resources/Localizable.xcstrings`. Keys
/// are the English text, so a missing entry still reads correctly.
enum ShellStrings {
    static var appName: String { String(localized: "Chrono", bundle: .module) }

    // Routes: sidebar titles and screen titles.
    static var timer: String { SharedStrings.timer }
    static var liveTracker: String { String(localized: "Live Tracker", bundle: .module) }
    static var timeline: String { String(localized: "Timeline", bundle: .module) }
    static var weeklyTimeline: String { String(localized: "Weekly Timeline", bundle: .module) }
    static var analytics: String { String(localized: "Analytics", bundle: .module) }
    static var projectsAndTags: String { String(localized: "Projects & Tags", bundle: .module) }
    static var settings: String { String(localized: "Settings", bundle: .module) }
    static var scheduleAndWorkweek: String { String(localized: "Schedule & Workweek", bundle: .module) }
    static var appearance: String { String(localized: "Appearance", bundle: .module) }
    static var backupAndExport: String { String(localized: "Backup & Export", bundle: .module) }

    // Sidebar groups.
    static var workspace: String { String(localized: "Workspace", bundle: .module) }
    static var preferences: String { String(localized: "Preferences", bundle: .module) }

    // Actions.
    static var newLogEntry: String { String(localized: "New Log Entry…", bundle: .module) }
    static var newTagMenu: String { String(localized: "New Tag…", bundle: .module) }
    static var newTag: String { String(localized: "New Tag", bundle: .module) }
    static var startTimer: String { String(localized: "Start Timer", bundle: .module) }
    static var stopAndCommit: String { String(localized: "Stop & Commit", bundle: .module) }
    static var addTag: String { String(localized: "Add Tag…", bundle: .module) }
    static var commandPalette: String { String(localized: "Command Palette…", bundle: .module) }
    static var spaceKey: String { String(localized: "Space", bundle: .module) }

    // Menus.
    static var settingsMenu: String { String(localized: "Settings…", bundle: .module) }
    static var themeMenu: String { String(localized: "Theme", bundle: .module) }

    // Toolbar and screens.
    static var searchPrompt: String { String(localized: "Quick search or command…", bundle: .module) }
    static var notBuiltYet: String { String(localized: "Not built yet.", bundle: .module) }
    static func today(_ date: String) -> String { String(localized: "Today, \(date)", bundle: .module) }

    // Appearance screen.
    static var appearanceSubtitle: String {
        String(localized: "Choose the theme by name. It applies at once.", bundle: .module)
    }

    // Theme names.
    static var obsidianChrono: String { String(localized: "Obsidian Chrono", bundle: .module) }
    static var tokyoNightStorm: String { String(localized: "Tokyo Night Storm", bundle: .module) }
    static var catppuccinMocha: String { String(localized: "Catppuccin Mocha", bundle: .module) }

    // Alerts and startup failure.
    static var themeSaveFailedTitle: String { String(localized: "Chrono couldn't save the theme", bundle: .module) }
    static func themeSaveFailedMessage(_ reason: String) -> String {
        String(localized: "The theme applies until you quit. \(reason)", bundle: .module)
    }
    static var ok: String { SharedStrings.ok }
    static var startupHeadline: String { String(localized: "Chrono can't open its database", bundle: .module) }
    static func startupExplanation(_ path: String) -> String {
        String(
            localized: """
                The file at \(path) couldn't be opened. Chrono didn't change it. \
                Quit, then make a copy of the file before trying anything else.
                """,
            bundle: .module)
    }
    static var details: String { String(localized: "Details", bundle: .module) }
    static var quitChrono: String { String(localized: "Quit Chrono", bundle: .module) }
}
