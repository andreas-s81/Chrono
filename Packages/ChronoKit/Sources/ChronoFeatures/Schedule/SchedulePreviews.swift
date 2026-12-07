import ChronoCore
import ChronoDesign
import SwiftUI

/// The schedule views in both themes (NFR AR10), over fakes: no database, network or notifications.
extension ScheduleScreenViewModel {
    static func preview(_ stores: Stores = InMemoryStores().stores) -> ScheduleScreenViewModel {
        let time = FixedTimeSource(.distantPast)
        let calendar = Calendar.autoupdatingCurrent
        return ScheduleScreenViewModel(
            stores: stores,
            sync: HolidaySync(source: FakeHolidaySource(), stores: stores, time: time, calendar: calendar),
            access: NotificationAccess(center: FakeReminderCenter()), time: time, calendar: calendar)
    }
}

#Preview("Screen") {
    @Previewable @State var model = ScheduleScreenViewModel.preview()
    ThemePreviews {
        ScheduleScreen(model: model, title: "Schedule & Workweek")
    }
    .frame(width: 2_400, height: 1_240)
}

#Preview("Narrow") {
    @Previewable @State var model = ScheduleScreenViewModel.preview()
    ThemePreviews {
        ScheduleScreen(model: model, title: "Schedule & Workweek")
    }
    .frame(width: 1_360, height: 1_900)
}

#Preview("Country picker") {
    @Previewable @State var model = ScheduleScreenViewModel.preview()
    ThemePreviews {
        CountryPicker(model: model)
    }
    .frame(width: 600, height: 480)
}

#Preview("Work target") {
    @Previewable @State var model = WorkTargetViewModel.preview()
    ThemePreviews {
        WorkTargetCard(model: model)
    }
    .frame(width: 560, height: 160)
}

extension WorkTargetViewModel {
    static func preview(_ stores: Stores = InMemoryStores().stores) -> WorkTargetViewModel {
        let calendar = Calendar.autoupdatingCurrent
        return WorkTargetViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: calendar),
            days: ManualDayChangeSource(), time: FixedTimeSource(.distantPast), calendar: calendar)
    }
}
