import ChronoCore
import Foundation

/// The schedule module's user-facing text (NFR MN5), in `ChronoFeatures/Resources/Localizable.xcstrings`.
enum ScheduleStrings {
    // Header.
    static var preferences: String { ShellStrings.preferences }
    static var subtitle: String {
        String(
            localized: "Define your working rhythm, rest reminders, public holidays and shortcuts.",
            bundle: .module)
    }
    static var resetDefaults: String { String(localized: "Reset Defaults", bundle: .module) }
    static var unreadable: String {
        String(
            localized:
                "Chrono couldn't read your saved schedule. These are the defaults; your next change replaces it.",
            bundle: .module)
    }
    static var saveFailedTitle: String { String(localized: "Couldn't save the schedule", bundle: .module) }
    static func changeFailed(_ reason: String) -> String {
        String(localized: "The change wasn't saved. \(reason)", bundle: .module)
    }
    /// A dialog's Apply failed; it stays open.
    static func dialogFailed(_ reason: String) -> String {
        String(localized: "Your changes are still here. \(reason)", bundle: .module)
    }
    static var resetQuestion: String {
        String(localized: "Reset all settings on this screen to their defaults?", bundle: .module)
    }
    static var resetDetail: String { String(localized: "Your existing overtime stays.", bundle: .module) }
    static var reset: String { String(localized: "Reset", bundle: .module) }

    // Dialogs (D32, D33).
    static var cancel: String { SharedStrings.cancel }
    static var apply: String { String(localized: "Apply", bundle: .module) }
    static var close: String { String(localized: "Close", bundle: .module) }

    // Workweek card.
    static var workweekTitle: String { String(localized: "Workweek & Capacity", bundle: .module) }
    static var workweekSubtitle: String {
        String(localized: "Working days, required hours and how they spread over the week.", bundle: .module)
    }
    static var activeDays: String { String(localized: "Active Working Days", bundle: .module) }
    static var workweekScheduleTitle: String { String(localized: "Workweek Schedule", bundle: .module) }
    static var workweekDialogSubtitle: String {
        String(localized: "Working days, weekly hours and the core window.", bundle: .module)
    }
    /// "Mon–Fri · 40.0h/week (8.0h/day even) · Core 09:00–17:30".
    static func workweekLine(days: String, weekly: String, daily: String, core: String) -> String {
        String(localized: "\(days) · \(weekly)/week (\(daily)/day even) · Core \(core)", bundle: .module)
    }
    /// "Mon, Wed, Fri · 24.0h/week (flexible) · Core 09:00–17:30".
    static func flexibleWorkweekLine(days: String, weekly: String, core: String) -> String {
        String(localized: "\(days) · \(weekly)/week (flexible) · Core \(core)", bundle: .module)
    }
    /// "Mon–Fri": a run of days.
    static func dayRun(_ first: String, _ last: String) -> String { SharedStrings.span(first, last) }
    static func lunchOutsideWindow(_ start: String) -> String {
        String(
            localized:
                "Lunch at \(start) falls outside this core window. Move it under Breaks › Lunch Deduction first.",
            bundle: .module)
    }
    static var off: String { String(localized: "OFF", bundle: .module) }
    static var dayOff: String { String(localized: "Day Off", bundle: .module) }
    static var weeklyHoursTitle: String { String(localized: "Weekly Target Hours", bundle: .module) }
    static var weeklyHoursSubtitle: String { String(localized: "Hours you mean to work in a week", bundle: .module) }
    static var hoursUnit: String { SharedStrings.hoursUnit }
    static var moreHours: String { String(localized: "Half an hour more", bundle: .module) }
    static var fewerHours: String { String(localized: "Half an hour less", bundle: .module) }
    static var distributionTitle: String { String(localized: "Daily Distribution", bundle: .module) }
    static var distributionSubtitle: String {
        String(localized: "The same every day, or hours per day", bundle: .module)
    }
    static func even(_ average: Duration, locale: Locale) -> String {
        String(localized: "Even (\(decimal(average, locale: locale))/day)", bundle: .module)
    }
    /// `8.0h`.
    static func decimal(_ duration: Duration, locale: Locale) -> String {
        duration.formatted(DurationFormat.decimalHours.locale(locale))
    }
    /// "37 hours, 30 minutes": what VoiceOver reads for a figure like `37.5h`.
    static func spoken(_ duration: Duration, locale: Locale) -> String {
        duration.formatted(.units(allowed: [.hours, .minutes], width: .wide).locale(locale))
    }
    /// `45m`, `1h 20m`.
    static func compact(_ duration: Duration, locale: Locale) -> String {
        duration.formatted(DurationFormat.compact.locale(locale))
    }
    static var flexible: String { String(localized: "Flexible", bundle: .module) }
    static var coreWindowTitle: String { String(localized: "Core Work Window", bundle: .module) }
    static var coreWindowSubtitle: String {
        String(localized: "The part of the day meant for deep work", bundle: .module)
    }
    static var coreStart: String { String(localized: "Starts", bundle: .module) }
    static var coreEnd: String { String(localized: "Ends", bundle: .module) }
    static func coreIn(_ time: String) -> String { String(localized: "\(time) Core In", bundle: .module) }
    static func coreOut(_ time: String) -> String { String(localized: "\(time) Core Out", bundle: .module) }
    static func timeRange(_ start: String, _ end: String) -> String {
        String(localized: "\(start) — \(end)", bundle: .module)
    }
    static func dayCount(_ count: Int) -> String { String(localized: "\(count) days", bundle: .module) }
    static func daysSummary(_ count: Int, average: Duration, locale: Locale) -> String {
        let days = dayCount(count)
        let pace = decimal(average, locale: locale)
        return String(localized: "\(days) · \(pace)/day avg", bundle: .module)
    }
    /// "39.0 of 40.0 h · 1.0 h left", or "… over".
    static func flexibleSum(_ sum: Duration, of weekly: Duration, difference: Duration, locale: Locale) -> String {
        let isShort = difference > .zero
        let logged = SharedStrings.hours(sum, locale: locale)
        let total = SharedStrings.hours(weekly, locale: locale)
        let amount = SharedStrings.hours(isShort ? difference : .zero - difference, locale: locale)
        return isShort
            ? String(localized: "\(logged) of \(total) h · \(amount) h left", bundle: .module)
            : String(localized: "\(logged) of \(total) h · \(amount) h over", bundle: .module)
    }

    static func issue(_ error: ScheduleValidationError, calendar: Calendar) -> String {
        switch error {
        case .noActiveDays: String(localized: "Choose at least one working day.", bundle: .module)
        case .weeklyTargetOutOfRange:
            String(localized: "The weekly target must be between 0.5 and 112 hours.", bundle: .module)
        case .dailyTargetOutOfRange(let day):
            String(
                localized: "\(calendar.weekdaySymbols[day.rawValue - 1]) must have between 0.5 and 16 hours.",
                bundle: .module)
        case .flexibleSumMismatch:
            String(localized: "The days don't add up to the weekly target.", bundle: .module)
        case .flexibleDayNotActive:
            String(localized: "A day that is off still has hours.", bundle: .module)
        case .invalidCoreWindow:
            String(localized: "The core window must start before it ends.", bundle: .module)
        case .lunchOutOfRange: String(localized: "Check the lunch rule's values.", bundle: .module)
        case .lunchStartOutOfRange:
            String(localized: "The lunch break must lie inside the core window.", bundle: .module)
        case .invalidRegion: String(localized: "Choose the country and region again.", bundle: .module)
        case .overtimeSeedOutOfRange:
            String(localized: "Existing overtime must be within 1,000 hours.", bundle: .module)
        case .defaultTitleTooLong: String(localized: "The default title is too long.", bundle: .module)
        }
    }

    // Overtime card (D25).
    static var overtimeTitle: String { String(localized: "Overtime", bundle: .module) }
    static var overtimeSubtitle: String {
        String(localized: "Logged time beyond the targets, since your first entry", bundle: .module)
    }
    static var overtimeSeedLabel: String { String(localized: "Existing overtime", bundle: .module) }
    static var overtimeSeedDetail: String {
        String(localized: "Hours from before Chrono, as 37:20 or 37.5. Negative if you owe time.", bundle: .module)
    }
    static var overtimeSeedInvalid: String { String(localized: "Enter hours, such as 12:30 or -2.5.", bundle: .module) }
    static var overtimeTotalLabel: String { String(localized: "Total overtime", bundle: .module) }
    /// "Overtime +2h 5m", "Overtime −45m".
    static func overtime(_ value: Duration, locale: Locale) -> String {
        String(localized: "Overtime \(signed(value, locale: locale))", bundle: .module)
    }
    /// "+2h 5m", "−45m", "0m".
    static func signed(_ value: Duration, locale: Locale) -> String {
        let magnitude = (value < .zero ? .zero - value : value).formatted(DurationFormat.compact.locale(locale))
        guard value != .zero else { return magnitude }
        return (value < .zero ? "−" : "+") + magnitude
    }

    // New entries card.
    static var newEntriesTitle: String { String(localized: "New Entries", bundle: .module) }
    static var newEntriesSubtitle: String { String(localized: "Title for entries without one", bundle: .module) }
    static var defaultTitleLabel: String { String(localized: "Default title", bundle: .module) }
    static var defaultTitleDetail: String {
        String(
            localized: "Used when a new entry or timer starts with no title. Leave empty for “Work”.",
            bundle: .module)
    }
    /// What a blank default title means.
    static var builtInDefaultTitle: String { String(localized: "Work", bundle: .module) }

    // Automation card.
    static var automationTitle: String { String(localized: "Automatic Breaks & Ergonomics", bundle: .module) }
    static var automationSubtitle: String { String(localized: "Rest reminders and idle detection", bundle: .module) }
    static var lunchTitle: String { String(localized: "Lunch Deduction", bundle: .module) }
    /// "Deduct 45m after 5.0 continuous hours", "… · automatic", or "Off" (D33).
    static func lunchSummary(_ rule: LunchRule, isOn: Bool, locale: Locale) -> String {
        guard isOn else { return lunchOff }
        let amount = compact(rule.deduction, locale: locale)
        let threshold = SharedStrings.hours(rule.threshold, locale: locale)
        return rule.mode == .automatic
            ? String(localized: "Deduct \(amount) after \(threshold) continuous hours · automatic", bundle: .module)
            : String(localized: "Deduct \(amount) after \(threshold) continuous hours", bundle: .module)
    }
    static var lunchOff: String { String(localized: "Off", bundle: .module) }
    static var configure: String { String(localized: "Configure", bundle: .module) }
    static var lunchSubtitle: String {
        String(localized: "Suggest a midday break after continuous work.", bundle: .module)
    }
    static var lunchEnable: String { String(localized: "Enable Lunch Deduction", bundle: .module) }
    static var lunchAfter: String { String(localized: "After Continuous Work", bundle: .module) }
    static var lunchDuration: String { String(localized: "Break Duration", bundle: .module) }
    static var lunchWhen: String { String(localized: "When Triggered", bundle: .module) }
    static var lunchStart: String { String(localized: "Lunch Starts", bundle: .module) }
    static func lunchMode(_ mode: LunchMode) -> String {
        switch mode {
        case .ask: String(localized: "Ask first", bundle: .module)
        case .automatic: String(localized: "Auto-deduct", bundle: .module)
        }
    }
    /// The dialog's info line for the chosen mode, with the break length.
    static func lunchInfo(_ mode: LunchMode, length: String) -> String {
        switch mode {
        case .ask:
            String(localized: "Skipped when the session already has a pause of \(length) or longer.", bundle: .module)
        case .automatic:
            String(
                localized: "Deducted when you log a session, unless it already has a pause of \(length) or longer.",
                bundle: .module)
        }
    }
    static var idleTitle: String { String(localized: "System Idle Threshold", bundle: .module) }
    static var idleSubtitle: String {
        String(localized: "Ask what to do after this long without input", bundle: .module)
    }
    static func minutes(_ count: Int) -> String { String(localized: "\(count) min", bundle: .module) }
    static var rhythmTitle: String { String(localized: "Micro-Break Rhythm", bundle: .module) }
    /// Under the rhythm tiles: the daily rest of D8, or that there are no reminders.
    static func rhythmDetail(dailyRest: Duration, locale: Locale) -> String {
        guard dailyRest > .zero else {
            return String(localized: "No break reminders while you work.", bundle: .module)
        }
        let rest = dailyRest.formatted(DurationFormat.compact.locale(locale))
        return String(localized: "Short pause reminders: about \(rest) of breaks on an average day.", bundle: .module)
    }
    static func rhythm(_ rhythm: BreakRhythm) -> String {
        switch rhythm {
        case .standard: String(localized: "Standard", bundle: .module)
        case .pomodoro: String(localized: "Pomodoro", bundle: .module)
        case .deepSprint: String(localized: "Deep Sprint", bundle: .module)
        case .off: SharedStrings.none
        }
    }
    /// "50m / 10m", or "No reminders" for Off.
    static func cycle(_ rhythm: BreakRhythm, locale: Locale) -> String {
        guard let cycle = rhythm.cycle else { return String(localized: "No reminders", bundle: .module) }
        let work = cycle.work.formatted(DurationFormat.compactMinutes.locale(locale))
        let rest = cycle.rest.formatted(DurationFormat.compactMinutes.locale(locale))
        return SharedStrings.ratio(work, rest)
    }
    static var notificationsOff: String { String(localized: "Notifications are off for Chrono", bundle: .module) }
    static var openSettings: String { String(localized: "Open System Settings", bundle: .module) }

    // Sidebar footer.
    static var workTarget: String { String(localized: "Work Target", bundle: .module) }
    static func dayOffTarget(_ logged: String) -> String {
        String(localized: "\(logged) / day off", bundle: .module)
    }
    static var notRecording: String { String(localized: "Not recording", bundle: .module) }

    // Summary strip.
    static var summaryWeekly: String { SharedStrings.weekly }
    static var summaryPace: String { String(localized: "Pace", bundle: .module) }
    static var summaryActive: String { String(localized: "Active", bundle: .module) }
    static var summaryNextHoliday: String { String(localized: "Next holiday:", bundle: .module) }
    static func activeDayCount(_ count: Int) -> String {
        String(localized: "\(count) active days", bundle: .module)
    }
    static func pace(_ amount: Duration, locale: Locale) -> String {
        String(localized: "\(SharedStrings.hours(amount, locale: locale)) h/day", bundle: .module)
    }
    static var none: String { SharedStrings.none }
    static var noHolidayRegion: String { String(localized: "No holidays chosen", bundle: .module) }
    static func week(_ number: Int, removed: Duration, locale: Locale) -> String {
        let week = String(localized: "Week \(number)", bundle: .module)
        guard removed > .zero else { return week }
        return SharedStrings.reduced(week, by: compact(removed, locale: locale))
    }

    // Tabs.
    static var tabsLabel: String { String(localized: "Settings sections", bundle: .module) }
    static func tab(_ tab: SettingsTab) -> String {
        switch tab {
        case .workweek: String(localized: "Workweek & Overtime", bundle: .module)
        case .breaks: String(localized: "Breaks & Nudges", bundle: .module)
        case .holidays: String(localized: "Holidays", bundle: .module)
        case .general: String(localized: "General & Shortcuts", bundle: .module)
        }
    }
}
