import Foundation

/// The design system's own user-facing text (spec foundation, NFR MN5). Every string is looked up in
/// `Resources/Localizable.xcstrings`; the keys are the English text, so a missing entry still reads correctly.
public enum DesignStrings {
    /// The default accessibility label of progress views.
    public static var progress: String { String(localized: "Progress", bundle: .module) }

    /// "68 percent".
    public static func percent(_ value: Int) -> String {
        String(localized: "\(value) percent", bundle: .module)
    }

    /// "4 of 5".
    public static func count(_ filled: Int, of total: Int) -> String {
        String(localized: "\(filled) of \(total)", bundle: .module)
    }

    /// "1 entry", "5 entries".
    public static func entries(_ count: Int) -> String {
        count == 1
            ? String(localized: "1 entry", bundle: .module)
            : String(localized: "\(count) entries", bundle: .module)
    }

    /// "Tag deepwork".
    public static func tag(_ name: String) -> String {
        String(localized: "Tag \(name)", bundle: .module)
    }

    /// A status badge's text.
    public static var recordingActive: String { String(localized: "Recording active", bundle: .module) }
    public static var timerPaused: String { String(localized: "Timer paused", bundle: .module) }
    public static var idle: String { String(localized: "Idle", bundle: .module) }

    /// Spoken names of modifier and special keys, for `Keycap`.
    public static func keyName(_ symbol: String) -> String? {
        switch symbol {
        case "⌃": String(localized: "Control", bundle: .module)
        case "⌥": String(localized: "Option", bundle: .module)
        case "⇧": String(localized: "Shift", bundle: .module)
        case "⌘": String(localized: "Command", bundle: .module)
        case "⏎", "↩": String(localized: "Return", bundle: .module)
        case "⎋": String(localized: "Escape", bundle: .module)
        case "⌫": String(localized: "Delete", bundle: .module)
        case "⇥": String(localized: "Tab", bundle: .module)
        case ",": String(localized: "Comma", bundle: .module)
        case ".": String(localized: "Period", bundle: .module)
        case "←": String(localized: "Left Arrow", bundle: .module)
        case "→": String(localized: "Right Arrow", bundle: .module)
        case "↑": String(localized: "Up Arrow", bundle: .module)
        case "↓": String(localized: "Down Arrow", bundle: .module)
        default: nil
        }
    }
}
