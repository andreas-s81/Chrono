import ChronoCore
import Foundation

/// The words of the nudges and of refused outside commands (spec automation D3, D5, D10).
enum NudgeStrings {
    static var morningTitle: String { String(localized: "Good morning", bundle: .module) }
    static var morningBody: String {
        String(localized: "Nothing is being tracked yet. Start tracking?", bundle: .module)
    }
    static var notToday: String { String(localized: "Not Today", bundle: .module) }
    static var eveningTitle: String { String(localized: "Still tracking", bundle: .module) }
    /// "“Review” has run 8h 12m. Stop now?"
    static func eveningBody(title: String, active: String) -> String {
        String(localized: "“\(title)” has run \(active). Stop now?", bundle: .module)
    }
    static var untitled: String { String(localized: "Your session", bundle: .module) }
    static func tracking(_ title: String) -> String {
        String(localized: "Tracking “\(title)”.", bundle: .module)
    }
    static var logged: String { String(localized: "Logged the session.", bundle: .module) }
    static var askingAboutLunch: String {
        String(localized: "Chrono is asking about the lunch deduction in the menu bar.", bundle: .module)
    }
    static var nothingTracked: String { String(localized: "Nothing is being tracked.", bundle: .module) }
    static var cardTitle: String { String(localized: "Nudges & Shortcuts", bundle: .module) }
    static var cardSubtitle: String {
        String(localized: "Reminders for when you forget to start or stop. Saved at once.", bundle: .module)
    }
    static var morningSwitch: String { String(localized: "Morning nudge", bundle: .module) }
    static var morningDetail: String {
        String(localized: "On the first unlock of a workday, offer to start tracking.", bundle: .module)
    }
    static var eveningSwitch: String { String(localized: "Evening nudge", bundle: .module) }
    /// "When a session runs 30m past the core work window, offer to stop it."
    static func eveningDetail(_ grace: String) -> String {
        String(localized: "When a session runs \(grace) past the core work window, offer to stop it.", bundle: .module)
    }
    static var shortcutsNote: String {
        String(
            localized: "Shortcuts, Spotlight and chrono:// links can start, stop and pause the timer.",
            bundle: .module)
    }
    static func saveFailed(_ reason: String) -> String {
        String(localized: "Couldn't save the nudges: \(reason)", bundle: .module)
    }
    static var refusedTitle: String { String(localized: "Chrono didn't run that command", bundle: .module) }

    static func reason(_ refusal: RefusedCommand) -> String {
        switch refusal {
        case .url(.wrongScheme): String(localized: "The link isn't a Chrono link.", bundle: .module)
        case .url(.unknownCommand(let name)):
            String(localized: "Chrono has no command called “\(name)”.", bundle: .module)
        case .url(.titleTooLong): String(localized: "The title is longer than 500 characters.", bundle: .module)
        case .command(let error): reason(error)
        }
    }

    static func reason(_ error: AutomationError) -> String {
        switch error {
        case .unknownTag(let name): String(localized: "No tag is called “\(name)”.", bundle: .module)
        case .timer(let inner): ErrorStrings.reason(inner)
        }
    }
}

/// The nudge wording the composition root hands to the system adapter, and the reasons App Intents show, so the
/// strings stay in this module's String Catalog.
public enum AutomationNotifications {
    public static func wording(locale: Locale = .autoupdatingCurrent) -> NudgeWording {
        NudgeWording(
            morning: NudgeText(title: NudgeStrings.morningTitle, body: NudgeStrings.morningBody),
            morningStart: SharedStrings.start, morningNotToday: NudgeStrings.notToday,
            evening: { nudge in
                let title = name(nudge.title)
                let active = nudge.activeAtFire.formatted(DurationFormat.compact.locale(locale))
                return NudgeText(
                    title: NudgeStrings.eveningTitle, body: NudgeStrings.eveningBody(title: title, active: active))
            },
            eveningStop: MenuBarStrings.stop, eveningKeepRunning: TrackerStrings.keepRunning,
            refused: { NudgeText(title: NudgeStrings.refusedTitle, body: NudgeStrings.reason($0)) })
    }

    /// Why an outside command was refused, for an App Intent's error.
    public static func reason(_ error: AutomationError) -> String {
        NudgeStrings.reason(error)
    }

    /// What an App Intent says after running (spec automation D7, D8).
    public static func dialog(for outcome: AutomationOutcome) -> String {
        switch outcome {
        case .done(let session?): NudgeStrings.tracking(session.title.isEmpty ? NudgeStrings.untitled : session.title)
        case .done(nil): NudgeStrings.logged
        case .askedAboutLunch: NudgeStrings.askingAboutLunch
        }
    }

    /// The Current Session intent's answer when no session exists.
    public static var nothingTracked: String { NudgeStrings.nothingTracked }

    /// A session's name in a notification or an intent: its title, or "Your session".
    public static func name(_ title: String) -> String {
        title.isEmpty ? NudgeStrings.untitled : title
    }
}
