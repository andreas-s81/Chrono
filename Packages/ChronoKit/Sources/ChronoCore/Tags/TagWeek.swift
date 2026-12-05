import Foundation

/// The week a tag's progress is measured in (spec tags D5).
public enum TagWeek {
    /// The calendar week containing `date`, from its first weekday at 00:00 to the next one. The first weekday and
    /// time zone come from `calendar` (NFR MN6). `nil` only if the calendar has no week for the date.
    public static func interval(containing date: Date, calendar: Calendar) -> DateInterval? {
        calendar.dateInterval(of: .weekOfYear, for: date)
    }
}
