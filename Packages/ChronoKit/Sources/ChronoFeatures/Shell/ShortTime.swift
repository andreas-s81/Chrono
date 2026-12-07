import Foundation

extension Date {
    /// "17:36" or "5:36 PM": the user's 12 or 24 hour style (NFR MN6), in `calendar`'s time zone.
    func shortTime(locale: Locale, calendar: Calendar) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        style.timeZone = calendar.timeZone
        return formatted(style)
    }
}
