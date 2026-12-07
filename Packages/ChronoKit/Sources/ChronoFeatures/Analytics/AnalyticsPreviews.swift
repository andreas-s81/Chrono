import ChronoCore
import ChronoDesign
import SwiftUI

/// The analytics screen over sixteen weeks of sample history (NFR AR10): each range in Obsidian, and the default in
/// Tokyo Night.
private struct AnalyticsPreview: View {
    @State private var model: AnalyticsViewModel
    private let history: PreviewFixtures.History
    private let stores: Stores
    private let theme: ChronoTheme

    init(range: AnalyticsRange, theme: ChronoTheme) {
        let calendar = Calendar.autoupdatingCurrent
        history = PreviewFixtures.History(calendar: calendar)
        stores = InMemoryStores().stores
        let time = FixedTimeSource(history.now)
        let model = AnalyticsViewModel(
            stores: stores, targets: DailyTargetService(stores: stores, calendar: calendar),
            overtime: .preview(stores, time: time), days: ManualDayChangeSource(), time: time, calendar: calendar)
        model.show(range)
        _model = State(initialValue: model)
        self.theme = theme
    }

    var body: some View {
        AnalyticsScreen(model: model, copyToPasteboard: { _ in })
            .chronoTheme(theme)
            .frame(width: WindowLayout.defaultSize.width, height: WindowLayout.defaultSize.height)
            .task {
                // Previews are for looking, so a failed load only leaves the screen empty.
                try? await history.load(into: stores, session: nil)
            }
    }
}

#Preview("30D · Obsidian") { AnalyticsPreview(range: .thirtyDays, theme: .obsidian) }
#Preview("30D · Tokyo Night") { AnalyticsPreview(range: .thirtyDays, theme: .tokyoNight) }
#Preview("7D · Obsidian") { AnalyticsPreview(range: .sevenDays, theme: .obsidian) }
#Preview("90D · Obsidian") { AnalyticsPreview(range: .ninetyDays, theme: .obsidian) }
#Preview("YTD · Obsidian") { AnalyticsPreview(range: .yearToDate, theme: .obsidian) }
