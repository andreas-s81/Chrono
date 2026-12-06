import ChronoCore

/// Accessibility identifiers of the schedule module (NFR MN4), for UI tests.
public enum ScheduleAccessibilityID {
    public static let save = "schedule.save"
    public static let reset = "schedule.reset"
    public static let unsaved = "schedule.unsaved"
    public static func day(_ day: Weekday) -> String { "schedule.day.\(day)" }
    public static func preset(_ target: Duration) -> String { "schedule.preset.\(target.wholeMinutes)" }
    public static let weeklyValue = "schedule.weekly.value"
    public static let distribution = "schedule.distribution"
    public static let coreWindow = "schedule.coreWindow"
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
    public static let daysOffAdd = "schedule.daysOff.add"
    public static let daysOffKind = "schedule.daysOff.kind"
    public static let daysOffFrom = "schedule.daysOff.from"
    public static let daysOffTo = "schedule.daysOff.to"
    public static let daysOffPreview = "schedule.daysOff.preview"
    public static let daysOffWarning = "schedule.daysOff.warning"
    public static let daysOffConfirm = "schedule.daysOff.confirm"
    public static let daysOffList = "schedule.daysOff.list"
    public static func daysOffRow(_ first: DayKey) -> String { "schedule.daysOff.row.\(first)" }
    public static func daysOffRemove(_ first: DayKey) -> String { "schedule.daysOff.remove.\(first)" }
}
