import ChronoCore
import Foundation

/// A time of day in the user's 12 or 24 hour style (NFR MN6).
enum TimeOfDayFormat {
    static func text(_ time: TimeOfDay, calendar: Calendar, locale: Locale) -> String {
        let components = DateComponents(year: 2000, month: 1, day: 1, hour: time.hour, minute: time.minute)
        return calendar.date(from: components)?.shortTime(locale: locale, calendar: calendar) ?? ""
    }
}
