import ChronoCore
import Foundation

/// The words of the menu-bar item, its panel, the shortcut card and the toolbar hint (NFR MN5).
enum MenuBarStrings {
    static var ready: String { String(localized: "Ready", bundle: .module) }
    static var readyAccessibility: String { String(localized: "Chrono, ready", bundle: .module) }
    static func recordingAccessibility(_ time: String) -> String {
        String(localized: "Chrono, recording, \(time)", bundle: .module)
    }
    static func pausedAccessibility(_ time: String) -> String {
        String(localized: "Chrono, paused, \(time)", bundle: .module)
    }

    static var registrationFailed: String {
        String(localized: "macOS didn't accept this shortcut. Choose another.", bundle: .module)
    }
    static func saveFailed(_ reason: String) -> String {
        String(localized: "Couldn't save the shortcut: \(reason)", bundle: .module)
    }
    static var shortcutOff: String { String(localized: "No Shortcut", bundle: .module) }

    /// "⌥Space": the symbols are Apple's, the key's name is translated.
    static func keycap(_ choice: HotKeyChoice) -> String? {
        let modifiers: String
        switch choice {
        case .optionSpace: modifiers = "⌥"
        case .optionShiftSpace: modifiers = "⌥⇧"
        case .controlShiftSpace: modifiers = "⌃⇧"
        case .controlOptionCommandSpace: modifiers = "⌃⌥⌘"
        case .off: return nil
        }
        return modifiers + ShellStrings.spaceKey
    }

    static var readyToTrack: String { String(localized: "Ready to track", bundle: .module) }
    static var titlePrompt: String { String(localized: "What are you working on?", bundle: .module) }
    static var stop: String { String(localized: "Stop", bundle: .module) }
    static var openFullWindow: String { String(localized: "Open Full Window", bundle: .module) }
    static var openSettings: String { String(localized: "Open Settings", bundle: .module) }
    static var todaysWork: String { String(localized: "Today's Work", bundle: .module) }
    static var returnKey: String { "↵" }

    static var cardTitle: String { String(localized: "System & Shortcuts", bundle: .module) }
    static var cardSubtitle: String {
        String(localized: "Open Chrono at login and start the timer from anywhere.", bundle: .module)
    }
    static var launchAtLogin: String { String(localized: "Launch at Login", bundle: .module) }
    static var launchAtLoginDetail: String {
        String(localized: "Open Chrono when you log in to your Mac.", bundle: .module)
    }
    static var loginItemApproval: String {
        String(localized: "Allow Chrono under Login Items in System Settings.", bundle: .module)
    }
    static var loginItemUnavailable: String {
        String(localized: "This copy of Chrono can't open at login.", bundle: .module)
    }
    static var openSystemSettings: String { ScheduleStrings.openSettings }
    static func loginItemFailed(_ reason: String) -> String {
        String(localized: "Couldn't change Launch at Login: \(reason)", bundle: .module)
    }
    static var shortcutTitle: String { String(localized: "Quick Start Shortcut", bundle: .module) }
    static var shortcutCaption: String {
        String(localized: "Opens the menu-bar timer from any app.", bundle: .module)
    }
    static var shortcutPicker: String { String(localized: "Shortcut", bundle: .module) }
    /// The automation module's entry points (spec automation D13), named under the shortcut.
    static var automationNote: String {
        String(
            localized: "Shortcuts, Spotlight and chrono:// links can start, stop and pause the timer.",
            bundle: .module)
    }
    static var quickStart: String { String(localized: "quick start", bundle: .module) }
    static var panelTitle: String { String(localized: "Chrono Quick Start", bundle: .module) }
}
