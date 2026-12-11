import ChronoCore
import ChronoDesign
import SwiftUI

/// The tracker views in both themes (NFR AR10), over fakes.
extension TrackerViewModel {
    static func preview(_ stores: Stores = InMemoryStores().stores) -> TrackerViewModel {
        let time = FixedTimeSource(.distantPast)
        let calendar = Calendar.autoupdatingCurrent
        let timer = TimerService(activeSession: stores.activeSession, time: time)
        return TrackerViewModel(
            stores: stores,
            controls: TimerControlsViewModel(stores: stores, timer: timer, time: time, calendar: calendar),
            targets: DailyTargetService(stores: stores, calendar: calendar), days: ManualDayChangeSource(),
            calendar: calendar)
    }
}

#Preview("Screen") {
    @Previewable @State var model = TrackerViewModel.preview()
    ThemePreviews {
        TrackerScreen(model: model) {}
    }
    .frame(width: 2_400, height: 1_100)
}

#Preview("Narrow") {
    @Previewable @State var model = TrackerViewModel.preview()
    ThemePreviews {
        TrackerScreen(model: model) {}
    }
    .frame(width: 1_360, height: 1_600)
}

#Preview("New entry") {
    @Previewable @State var model = TrackerViewModel.preview()
    ThemePreviews {
        if let editor = model.editor {
            EntryEditorSheet(model: editor, calendar: model.calendar)
        }
    }
    .frame(width: 1_100, height: 640)
    .onAppear { model.presentNewEntry() }
}

#Preview("Tag picker") {
    @Previewable @State var model = TrackerViewModel.preview()
    ThemePreviews {
        TagPicker(controls: model.controls)
    }
    .frame(width: 560, height: 320)
}

#Preview("Recording dot") {
    @Previewable @State var model = TrackerViewModel.preview()
    ThemePreviews {
        RecordingDot(model: model.controls)
    }
}
