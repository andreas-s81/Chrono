import ChronoCore
import ChronoDesign
import SwiftUI

/// Analytics (spec analytics): the range, four figures, the daily trend, the categories, overtime and the heatmap.
public struct AnalyticsScreen: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable private var model: AnalyticsViewModel
    @State private var exporter: AnalyticsExporter

    /// `copyToPasteboard` receives the report's JSON; the app supplies the pasteboard write.
    public init(model: AnalyticsViewModel, copyToPasteboard: @escaping (String) -> Void) {
        self.model = model
        _exporter = State(initialValue: AnalyticsExporter(copy: copyToPasteboard))
    }

    private var format: AnalyticsFormat { AnalyticsFormat(locale: locale, calendar: model.calendar) }

    /// The figures at this moment, with everything a card or a file needs to draw them.
    private func context(_ report: AnalyticsReport) -> ReportContext {
        ReportContext(
            report: report, tags: Dictionary(uniqueKeysWithValues: model.tags.map { ($0.id, $0) }), format: format,
            theme: theme, overtime: model.overtime.report)
    }

    /// Exports what the screen shows now: the same read pass, at the same moment (spec D12).
    private func export(_ export: ReportExport) {
        guard let report = model.report(at: model.now) else { return }
        exporter.run(export, context(report), generatedAt: model.now)
    }

    public var body: some View {
        VStack(spacing: Spacing.xl) {
            AnalyticsHeader(model: model, export: export)
            if let failure = model.failure {
                Text(failure)
                    .chronoFont(.body)
                    .foregroundStyle(theme.colors.statusDanger)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier(AnalyticsAccessibilityID.failure)
            }
            ScrollView {
                TimelineView(.everyMinute) { _ in
                    if let report = model.report(at: model.now) {
                        AnalyticsContent(context: context(report), hovered: $model.hoveredDay, export: export)
                    }
                }
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.hidden)
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(theme.colors.surfaceBase)
        // The subscriptions belong to the visible screen; a range change restarts them (spec D15).
        .task(id: model.range) { await model.run() }
        .fileExporter(
            isPresented: $exporter.isPresented, document: exporter.file, contentType: exporter.contentType,
            defaultFilename: exporter.filename, onCompletion: exporter.finished
        )
        .alert(
            exporter.failure ?? "",
            isPresented: Binding(get: { exporter.failure != nil }, set: { _ in exporter.failure = nil })
        ) {
            Button(SharedStrings.ok) { exporter.failure = nil }
        }
    }
}

/// The figures and charts for one report.
private struct AnalyticsContent: View {
    let context: ReportContext
    @Binding var hovered: DayKey?
    let export: (ReportExport) -> Void

    var body: some View {
        VStack(spacing: Spacing.xl) {
            AnalyticsFigureCards(report: context.report, format: context.format)
            ViewThatFits(in: .horizontal) {
                // As tall as each other: the row takes its taller card's height and both cards fill it.
                HStack(alignment: .top, spacing: Spacing.xl) {
                    trend
                    categories
                }
                .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: Spacing.xl) {
                    trend
                    categories
                }
            }
            AnalyticsOvertimeCard(
                overtime: context.overtime, format: context.format, save: { export(.image(.overtime)) })
            AnalyticsHeatmapCard(
                report: context.report, format: context.format, save: { export(.image(.heatmap)) })
        }
    }

    private var trend: some View {
        AnalyticsTrendCard(
            report: context.report, format: context.format, hovered: $hovered, save: { export(.image(.trend)) })
    }

    private var categories: some View {
        AnalyticsCategoryCard(
            report: context.report, tags: context.tags, format: context.format,
            save: { export(.image(.categories)) })
    }
}
