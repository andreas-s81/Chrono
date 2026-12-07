import ChronoCore

/// Accessibility identifiers of the schedule module (NFR MN4), for UI tests.
public enum ScheduleAccessibilityID {
    public static let reset = "schedule.reset"
    public static let resetConfirm = "schedule.reset.confirm"
    public static let workweekConfigure = "schedule.workweek.configure"
    public static let lunchConfigure = "schedule.lunch.configure"
    public static let lunchEnabled = "schedule.lunch.enabled"
    public static func lunchThreshold(_ value: Duration) -> String { "schedule.lunch.threshold.\(value.wholeMinutes)" }
    public static func lunchDeduction(_ value: Duration) -> String { "schedule.lunch.deduction.\(value.wholeMinutes)" }
    public static let lunchMode = "schedule.lunch.mode"
    public static let dialogNote = "schedule.dialog.note"
    public static let dialogCancel = "schedule.dialog.cancel"
    public static let dialogApply = "schedule.dialog.apply"
    public static let idleThreshold = "schedule.idleThreshold"
    public static func day(_ day: Weekday) -> String { "schedule.day.\(day)" }
    public static func preset(_ target: Duration) -> String { "schedule.preset.\(target.wholeMinutes)" }
    public static let weeklyValue = "schedule.weekly.value"
    public static let distribution = "schedule.distribution"
    public static let coreStart = "schedule.coreWindow.start"
    public static let coreEnd = "schedule.coreWindow.end"
    public static let automation = "schedule.automation"
    public static let lunchStart = "schedule.lunchStart"
    public static let country = "schedule.country"
    public static func countryRow(_ code: String) -> String { "schedule.country.\(code)" }
    public static let countrySearch = "schedule.country.search"
    public static let region = "schedule.region"
    public static let adjustQuota = "schedule.adjustQuota"
    public static let holidayStatus = "schedule.holidays.status"
    public static let defaultTitle = "schedule.defaultTitle"
    public static let overtimeSeed = "schedule.overtimeSeed"
    public static let overtimeTotal = "schedule.overtimeTotal"
    public static let footer = "schedule.footer"
    public static let summary = "schedule.summary"
    public static func tab(_ tab: SettingsTab) -> String { "schedule.tab.\(tab.rawValue)" }
}
