import ChronoCore
import ChronoDesign
import SwiftUI

/// The title, the range picker and the Export menu (spec analytics D1, D12).
struct AnalyticsHeader: View {
    @Bindable var model: AnalyticsViewModel
    let export: (ReportExport) -> Void

    var body: some View {
        HStack(spacing: Spacing.xl) {
            Text(ShellStrings.analytics)
                .chronoFont(.sectionHeader)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            ChronoSegmentedControl(
                AnalyticsStrings.range, selection: Binding(get: { model.range }, set: { model.show($0) }),
                options: AnalyticsRange.allCases, title: AnalyticsStrings.range
            )
            .accessibilityIdentifier(AnalyticsAccessibilityID.range)
            exportMenu
        }
    }

    private var exportMenu: some View {
        Menu {
            Button(AnalyticsStrings.exportCSV) { export(.csv) }
                .accessibilityIdentifier(AnalyticsAccessibilityID.exportCSV)
            Button(AnalyticsStrings.exportPDF) { export(.pdf) }
                .accessibilityIdentifier(AnalyticsAccessibilityID.exportPDF)
            Divider()
            Button(AnalyticsStrings.copyJSON) { export(.json) }
                .accessibilityIdentifier(AnalyticsAccessibilityID.copyJSON)
        } label: {
            Label(AnalyticsStrings.exportReport, systemImage: AnalyticsSymbol.export)
        }
        .menuStyle(.button)
        .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
        .fixedSize()
        .accessibilityIdentifier(AnalyticsAccessibilityID.export)
    }
}
