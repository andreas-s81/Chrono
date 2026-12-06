import ChronoCore
import Foundation

/// Dates and durations as the timeline writes them, in the injected calendar's time zone.
struct TimelineFormat {
    let locale: Locale
    let calendar: Calendar

    private func styled(_ style: Date.FormatStyle) -> Date.FormatStyle {
        var style = style
        style.locale = locale
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return style
    }

    func date(_ day: DayKey) -> Date { day.noon(in: calendar) ?? .distantPast }

    func weekday(_ day: DayKey) -> String { date(day).formatted(styled(Date.FormatStyle().weekday(.abbreviated))) }

    func dayNumber(_ day: DayKey) -> String { date(day).formatted(styled(Date.FormatStyle().day())) }

    func monthDay(_ day: DayKey) -> String {
        date(day).formatted(styled(Date.FormatStyle().month(.abbreviated).day()))
    }

    /// "Monday, December 7" for VoiceOver.
    func spokenDay(_ day: DayKey) -> String {
        date(day).formatted(styled(Date.FormatStyle().weekday(.wide).month(.wide).day()))
    }

    func time(_ date: Date) -> String {
        date.formatted(styled(Date.FormatStyle(date: .omitted, time: .shortened)))
    }

    func range(_ start: Date, _ end: Date) -> String {
        TrackerViewStrings.range(time(start), time(end))
    }

    /// The label of a grid line.
    func hour(_ hour: Int, on day: DayKey) -> String {
        calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date(day)).map(time) ?? ""
    }

    func title(_ scope: TimelineScope, days: [DayKey]) -> String {
        guard let first = days.first, let last = days.last else { return "" }
        switch scope {
        case .day:
            return date(first).formatted(
                styled(Date.FormatStyle().weekday(.abbreviated).month(.abbreviated).day().year()))
        case .week:
            let end = date(last).formatted(styled(Date.FormatStyle().month(.abbreviated).day().year()))
            return TrackerViewStrings.range(monthDay(first), end)
        case .month:
            return date(first).formatted(styled(Date.FormatStyle().month(.wide).year()))
        }
    }

    /// "6.5h".
    func hours(_ duration: Duration) -> String {
        duration.formatted(DurationFormat.decimalHours.locale(locale))
    }

    func compact(_ duration: Duration) -> String {
        duration.formatted(DurationFormat.compact.locale(locale))
    }
}
