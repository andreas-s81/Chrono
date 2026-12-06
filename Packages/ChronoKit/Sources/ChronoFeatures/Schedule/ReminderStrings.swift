import ChronoCore
import Foundation

/// The words of the break reminders and the idle question (spec schedule D7, D11).
enum ReminderStrings {
    static var breakTitle: String { String(localized: "Time for a break", bundle: .module) }
    static func breakBody(work: String, rest: String) -> String {
        String(localized: "\(work) of focus — time for a \(rest) break", bundle: .module)
    }
    static var idleTitle: String { String(localized: "Welcome back", bundle: .module) }
    /// "You were away 32 min (11:00–11:32)."
    static func away(_ duration: String, from start: String, to end: String) -> String {
        String(localized: "You were away \(duration) (\(start)–\(end)).", bundle: .module)
    }
    static var keep: String { String(localized: "Keep", bundle: .module) }
    static var removeIdle: String { String(localized: "Remove Idle Time", bundle: .module) }
    static var split: String { String(localized: "Split Here", bundle: .module) }

    static func action(_ choice: IdleChoice) -> String {
        switch choice {
        case .keep: keep
        case .removeIdle: removeIdle
        case .split: split
        }
    }

    /// The idle question's sentence, with times in the user's 12 or 24 hour style (NFR MN6).
    static func message(_ prompt: IdlePrompt, calendar: Calendar, locale: Locale) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        style.timeZone = calendar.timeZone
        let length = prompt.period.duration.formatted(DurationFormat.compact.locale(locale))
        return away(length, from: prompt.period.start.formatted(style), to: prompt.period.end.formatted(style))
    }
}

/// The notification wording the composition root hands to the system adapter, so the strings stay in this module's
/// String Catalog.
public enum ScheduleNotifications {
    public static func wording(calendar: Calendar) -> ReminderWording {
        ReminderWording(
            breakReminder: { rhythm in
                let work = rhythm.work.formatted(DurationFormat.compactMinutes)
                let rest = rhythm.rest.formatted(DurationFormat.compactMinutes)
                return ReminderText(
                    title: ReminderStrings.breakTitle, body: ReminderStrings.breakBody(work: work, rest: rest))
            },
            idlePrompt: { prompt in
                ReminderText(
                    title: ReminderStrings.idleTitle,
                    body: ReminderStrings.message(prompt, calendar: calendar, locale: .autoupdatingCurrent))
            },
            actionTitle: { ReminderStrings.action($0) })
    }
}
