import ChronoCore
import ChronoDesign
import SwiftUI

/// What a report or a saved chart is drawn from: the figures and everything a card needs to draw itself, applied
/// explicitly. `ImageRenderer` neither draws scroll views nor inherits the screen's environment (spec analytics D13).
struct ReportContext {
    let report: AnalyticsReport
    let tags: [ChronoCore.Tag.ID: ChronoCore.Tag]
    let format: AnalyticsFormat
    let theme: ChronoTheme
    /// The Overtime card's figures (D19–D24); the same at any range.
    var overtime = OvertimeReport.empty
}

/// The charts that can be saved on their own.
enum ReportChart: CaseIterable {
    case trend, categories, overtime, heatmap
}

/// A dedicated, non-scrolling layout of the screen's cards, with no buttons or menus (D13).
struct ReportLayout: View {
    private enum Layout {
        static let width: CGFloat = 1_000
    }

    let context: ReportContext

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.lg) {
                Text(ShellStrings.analytics).chronoFont(.sectionHeader)
                Text(AnalyticsStrings.range(context.report.period.range))
                    .chronoFont(.monoCaption)
                    .foregroundStyle(context.theme.colors.textMuted)
                Text(context.report.period.today.description)
                    .chronoFont(.monoCaption)
                    .foregroundStyle(context.theme.colors.textMuted)
            }
            AnalyticsFigureCards(report: context.report, format: context.format)
            ReportCards.trend(context)
            ReportCards.categories(context)
            ReportCards.overtime(context)
            ReportCards.heatmap(context)
        }
        .padding(Spacing.xl)
        .frame(width: Layout.width, alignment: .topLeading)
        .reportEnvironment(context)
    }
}

/// One chart card on its own, as it is saved as an image.
struct ChartImage: View {
    private enum Layout {
        static let width: CGFloat = 760
    }

    let chart: ReportChart
    let context: ReportContext

    var body: some View {
        Group {
            switch chart {
            case .trend: ReportCards.trend(context)
            case .categories: ReportCards.categories(context)
            case .overtime: ReportCards.overtime(context)
            case .heatmap: ReportCards.heatmap(context)
            }
        }
        .padding(Spacing.xl)
        .frame(width: Layout.width)
        .reportEnvironment(context)
    }
}

/// The chart cards without their buttons.
@MainActor
enum ReportCards {
    static func trend(_ context: ReportContext) -> some View {
        AnalyticsTrendCard(report: context.report, format: context.format)
    }

    static func categories(_ context: ReportContext) -> some View {
        AnalyticsCategoryCard(report: context.report, tags: context.tags, format: context.format)
    }

    static func overtime(_ context: ReportContext) -> some View {
        AnalyticsOvertimeCard(overtime: context.overtime, format: context.format)
    }

    static func heatmap(_ context: ReportContext) -> some View {
        AnalyticsHeatmapCard(report: context.report, format: context.format)
    }
}

extension View {
    fileprivate func reportEnvironment(_ context: ReportContext) -> some View {
        self
            .background(context.theme.colors.surfaceBase)
            .chronoTheme(context.theme)
            .environment(\.locale, context.format.locale)
            .environment(\.calendar, context.format.calendar)
            .environment(\.timeZone, context.format.calendar.timeZone)
    }
}
