/// SF Symbol names of the schedule module (NFR MN4).
enum ScheduleSymbol {
    static let workweek = "calendar"
    static let automation = "timer.circle"
    static let holidays = "globe.europe.africa"
    static let upcoming = "calendar.badge.clock"
    static let overtime = "clock.badge.plus"
    static let newEntries = "plus.square"
    static let reset = "arrow.counterclockwise"
    static let save = "checkmark"
    static let more = "chevron.up"
    static let fewer = "chevron.down"
    static let breadcrumb = "chevron.right"
    static let choose = "chevron.up.chevron.down"
    static let selected = "checkmark"
    static let workTarget = "bolt.fill"
    static let warning = "exclamationmark.triangle"

    static func tab(_ tab: SettingsTab) -> String {
        switch tab {
        case .workweek: "calendar"
        case .breaks: "timelapse"
        case .holidays: "globe"
        case .general: "command"
        }
    }
}
