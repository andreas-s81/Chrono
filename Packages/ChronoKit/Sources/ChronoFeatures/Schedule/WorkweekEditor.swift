import ChronoCore
import Foundation
import Observation

/// The Workweek Schedule dialog (spec schedule D32): a copy of the stored settings whose active days, weekly target,
/// distribution and core window are edited, then stored with Apply. It is judged together with the rest as stored
/// now, so a lunch start the new core window leaves out disables Apply.
@MainActor
@Observable
public final class WorkweekEditor: Identifiable {
    /// The copy; only its workweek fields are written.
    public var value: ScheduleSettings
    /// A failed Apply; the dialog stays open with the copy.
    public private(set) var failure: String?
    public private(set) var isApplying = false
    private let screen: ScheduleScreenViewModel

    init(screen: ScheduleScreenViewModel) {
        self.screen = screen
        value = screen.settings
    }

    var calendar: Calendar { screen.calendar }

    /// The weekdays in the calendar's order (D2).
    public var weekdays: [Weekday] { screen.weekdays }

    public var dailyHours: [Weekday: Duration] { value.dailyHours(firstWeekday: calendar.firstWeekday) }

    /// The first rule the stored value with this workweek breaks.
    public var issue: ScheduleValidationError? {
        do {
            _ = try candidate.validated()
            return nil
        } catch {
            return error
        }
    }

    public var canApply: Bool { issue == nil && !isApplying }

    /// "5 days · 8.0h/day avg"; in Flexible how far the days are from the weekly target; else why Apply is off.
    public func footer(locale: Locale) -> String {
        switch issue {
        case nil:
            return ScheduleStrings.daysSummary(
                value.activeDays.count, average: WorkweekRules.averageDay(of: value), locale: locale)
        case .flexibleSumMismatch(let difference):
            let sum = value.dailyHours(firstWeekday: calendar.firstWeekday).values.reduce(.zero, +)
            return ScheduleStrings.flexibleSum(sum, of: value.weeklyTarget, difference: difference, locale: locale)
        case .lunchStartOutOfRange:
            let start = TimeOfDayFormat.text(candidate.automation.lunch.start, calendar: calendar, locale: locale)
            return ScheduleStrings.lunchOutsideWindow(start)
        case let other?:
            return ScheduleStrings.issue(other, calendar: calendar)
        }
    }

    /// Stores the workweek fields over the latest stored value; `false` when it failed and the dialog stays.
    public func apply() async -> Bool {
        guard canApply else { return false }
        isApplying = true
        defer { isApplying = false }
        let workweek = value
        do {
            try await screen.write { $0.takeWorkweek(from: workweek) }
            return true
        } catch {
            failure = ScheduleStrings.dialogFailed(ErrorStrings.reason(error))
            return false
        }
    }

    private var candidate: ScheduleSettings {
        var settings = screen.settings
        settings.takeWorkweek(from: value)
        return settings
    }
}
