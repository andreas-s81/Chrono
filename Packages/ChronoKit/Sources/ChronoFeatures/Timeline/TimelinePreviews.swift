import ChronoCore
import ChronoDesign
import SwiftUI

/// The timeline over the sample day (NFR AR10): week, day and month, each in both themes.
private struct TimelinePreview: View {
    @State private var model: TimelineViewModel
    private let sample: PreviewFixtures.SampleDay
    private let stores: Stores
    private let theme: ChronoTheme

    init(scope: TimelineScope, theme: ChronoTheme) {
        let calendar = Calendar.autoupdatingCurrent
        sample = PreviewFixtures.SampleDay(calendar: calendar)
        let time = FixedTimeSource(sample.now)
        stores = InMemoryStores().stores
        let timer = TimerService(activeSession: stores.activeSession, time: time)
        let controls = TimerControlsViewModel(stores: stores, timer: timer, time: time, calendar: calendar)
        let model = TimelineViewModel(
            stores: stores, controls: controls, targets: DailyTargetService(stores: stores, calendar: calendar),
            calendar: calendar, defaults: .standard)
        model.show(scope)
        _model = State(initialValue: model)
        self.theme = theme
    }

    var body: some View {
        TimelineScreen(model: model)
            .chronoTheme(theme)
            .frame(width: WindowLayout.defaultSize.width, height: WindowLayout.defaultSize.height)
            .task {
                // Previews are for looking, so a failed load only leaves the screen empty.
                try? await sample.load(into: stores)
            }
            .task { await model.controls.run() }
    }
}

#Preview("Week · Obsidian") { TimelinePreview(scope: .week, theme: .obsidian) }
#Preview("Week · Tokyo Night") { TimelinePreview(scope: .week, theme: .tokyoNight) }
#Preview("Day · Obsidian") { TimelinePreview(scope: .day, theme: .obsidian) }
#Preview("Day · Tokyo Night") { TimelinePreview(scope: .day, theme: .tokyoNight) }
#Preview("Month · Obsidian") { TimelinePreview(scope: .month, theme: .obsidian) }
#Preview("Month · Tokyo Night") { TimelinePreview(scope: .month, theme: .tokyoNight) }
