import Foundation

/// A timer command from outside Chrono's windows: an App Intent, a `chrono://` URL or a nudge's action (spec
/// automation D8, D10). `AutomationCommands` runs it.
public enum AutomationCommand: Sendable, Equatable {
    /// Starts a session, switching from a running one (D11). No title starts an untitled session.
    case start(title: String?, tags: [TagReference])
    /// Logs the session (D7).
    case stop
    case pause
    case resume
    /// Pauses a running session or resumes a paused one.
    case toggle
}

/// A tag named by its name or its short code, as typed in a URL or a shortcut. Matched without regard to case.
public struct TagReference: Sendable, Hashable {
    public let text: String

    public init(_ text: String) {
        self.text = text
    }

    /// Whether `tag` is the one meant.
    public func matches(_ tag: Tag) -> Bool {
        let wanted = text.trimmingCharacters(in: .whitespaces)
        if wanted.caseInsensitiveCompare(tag.name) == .orderedSame { return true }
        guard let code = tag.shortCode else { return false }
        return wanted.caseInsensitiveCompare(code) == .orderedSame
    }
}
