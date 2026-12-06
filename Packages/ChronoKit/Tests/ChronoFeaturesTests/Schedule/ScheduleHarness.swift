import ChronoCore
import Foundation

@testable import ChronoFeatures

/// A Berlin calendar with Monday-first weeks and English names.
let scheduleCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .gmt
    calendar.firstWeekday = 2
    calendar.minimumDaysInFirstWeek = 4
    return calendar
}()

/// A moment in December 2026 in `scheduleCalendar`; 5 December is a Saturday, 7 a Monday.
func december(_ day: Int, _ hour: Int = 9, _ minute: Int = 0) -> Date {
    scheduleCalendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))
        ?? .distantPast
}

@MainActor
final class Counter {
    var count = 0
}

/// The schedule screen on fakes: no network, no notifications.
@MainActor
struct ScheduleHarness {
    let stores: Stores
    let source = FakeHolidaySource()
    let reminders: FakeReminderCenter
    let time = ManualTimeSource(december(7))
    let sync: HolidaySync
    let model: ScheduleScreenViewModel
    /// How often the screen reported that notifications were just allowed.
    let allowed = Counter()

    init(stores: Stores = InMemoryStores().stores, authorization: ReminderAuthorization = .notDetermined) {
        self.stores = stores
        reminders = FakeReminderCenter(authorization: authorization)
        sync = HolidaySync(source: source, stores: stores, time: time, calendar: scheduleCalendar)
        let allowed = allowed
        model = ScheduleScreenViewModel(
            stores: stores, sync: sync, reminders: reminders, time: time, calendar: scheduleCalendar,
            notificationsAllowed: { allowed.count += 1 })
    }

    var storedSettings: ScheduleSettings? {
        get async throws { try await stores.settings.value(ScheduleSettings.self, for: .schedule) }
    }
}
