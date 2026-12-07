import ChronoCore
import Foundation

/// Durations, dates and shares as the analytics screen writes them, in the injected locale and calendar.
struct AnalyticsFormat {
    let locale: Locale
    let calendar: Calendar

    private var dates: TimelineFormat { TimelineFormat(locale: locale, calendar: calendar) }

    /// "128h 40m".
    func total(_ duration: Duration) -> String {
        duration.formatted(DurationFormat.hoursAndMinutes.locale(locale))
    }

    /// "5.8h".
    func hours(_ duration: Duration) -> String { dates.hours(duration) }

    func monthDay(_ day: DayKey) -> String { dates.monthDay(day) }

    /// "Mar" on the overtime chart's axis, "Mar 2026" in its table, "March 2026" when hovered or read aloud.
    func month(_ first: DayKey, width: MonthWidth) -> String {
        guard let noon = first.noon(in: calendar) else { return first.description }
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        switch width {
        case .axis: style = style.month(.abbreviated)
        case .table: style = style.month(.abbreviated).year()
        case .full: style = style.month(.wide).year()
        }
        return noon.formatted(style)
    }

    enum MonthWidth {
        case axis, table, full
    }

    /// "162.50", "+2.50" and "+37.33h" (D20, D23).
    func ledger(_ duration: Duration) -> String { duration.formatted(DurationFormat.ledgerHours.locale(locale)) }
    func ledgerOvertime(_ duration: Duration) -> String {
        duration.formatted(DurationFormat.ledgerOvertime.locale(locale))
    }
    func overtimeTotal(_ duration: Duration) -> String {
        duration.formatted(DurationFormat.overtimeTotal.locale(locale))
    }

    func spokenDay(_ day: DayKey) -> String { dates.spokenDay(day) }

    /// The initial of the weekday in `row` of the heatmap, whose rows start on the calendar's first weekday.
    func weekdayInitial(row: Int) -> String {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return symbols[(calendar.firstWeekday - 1 + row) % symbols.count]
    }

    /// "+14.2%", "−3.0%".
    func change(_ fraction: Double) -> String {
        fraction.formatted(
            .percent.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)).locale(locale))
    }

    /// "42%".
    func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// The whole percent of a category row.
    func percent(whole: Int) -> String { percent(Double(whole) / 100) }

    /// A time of day, `minute` minutes after midnight: "9:30 AM".
    func clock(minute: Int) -> String {
        let base = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        let date = calendar.date(byAdding: .minute, value: minute, to: base) ?? base
        return dates.time(date)
    }

    /// "9:30 AM – 12:00 PM".
    func window(_ window: AnalyticsReport.PeakWindow) -> String {
        TrackerViewStrings.range(clock(minute: window.startMinute), clock(minute: window.endMinute))
    }
}
