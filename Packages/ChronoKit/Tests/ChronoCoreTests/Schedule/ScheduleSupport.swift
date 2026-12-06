import ChronoCore
import Foundation

/// A fixed Berlin calendar with Monday-first weeks.
let berlin: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .gmt
    calendar.firstWeekday = 2
    calendar.minimumDaysInFirstWeek = 4
    return calendar
}()

/// A moment on 2026-12-07 (a Monday) in Berlin.
func monday(_ hour: Int, _ minute: Int = 0) -> Date {
    berlin.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: hour, minute: minute)) ?? .distantPast
}

func day(_ month: Int, _ day: Int, year: Int = 2026) -> DayKey { DayKey(year: year, month: month, day: day) }

func holiday(_ key: DayKey, _ name: String = "Holiday", regions: [String]? = nil) -> PublicHoliday {
    PublicHoliday(day: key, localName: name, name: name, subdivisionCodes: regions)
}

func settings(_ change: (inout ScheduleSettings) -> Void = { _ in }) -> ScheduleSettings {
    var settings = ScheduleDefaults.settings
    change(&settings)
    return settings
}
