import Charts
import ChronoCore
import ChronoDesign
import SwiftUI

/// Tracked time per day against the day's target (spec analytics D7).
struct AnalyticsTrendCard: View {
    private enum Layout {
        static let chartHeight: CGFloat = 200
        static let swatch: CGFloat = 10
        static let targetWidth: CGFloat = 14
        static let targetLine: CGFloat = 2
        /// Up to this many days every day gets a label with its weekday.
        static let weekDays = 7
        static let axisLabels = 5
    }

    @Environment(\.chronoTheme) private var theme
    let report: AnalyticsReport
    let format: AnalyticsFormat
    /// The bar under the pointer; `nil` where nothing hovers (a saved image).
    var hovered: Binding<DayKey?>?
    var save: (() -> Void)?

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                header
                chart
                    .frame(height: Layout.chartHeight)
                    .overlay {
                        if report.isEmpty {
                            Text(AnalyticsStrings.emptyTitle)
                                .chronoFont(.body)
                                .foregroundStyle(theme.colors.textMuted)
                        }
                    }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .accessibilityIdentifier(AnalyticsAccessibilityID.trend)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack(spacing: Spacing.md) {
                    Text(AnalyticsStrings.trendTitle).chronoFont(.sectionHeader)
                    Text(rangeCaption)
                        .chronoFont(.monoCaption)
                        .foregroundStyle(theme.colors.textMuted)
                }
                Text(hoverText ?? AnalyticsStrings.trendSubtitle)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            Spacer()
            legend
            if let save {
                SaveImageButton(identifier: AnalyticsAccessibilityID.saveTrend, action: save)
            }
        }
    }

    private var rangeCaption: String {
        report.period.range == .yearToDate
            ? AnalyticsStrings.yearToDate : AnalyticsStrings.lastDays(count: report.days.count)
    }

    private var hoverText: String? {
        guard let day = hovered?.wrappedValue, let figure = report.days.first(where: { $0.day == day }) else {
            return nil
        }
        return AnalyticsStrings.dayTime(format.monthDay(day), format.total(figure.logged))
    }

    private var legend: some View {
        HStack(spacing: Spacing.xl) {
            HStack(spacing: Spacing.sm) {
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill(theme.colors.accentPrimary)
                    .frame(width: Layout.swatch, height: Layout.swatch)
                Text(AnalyticsStrings.legendTracked)
            }
            if let goal = report.goal {
                HStack(spacing: Spacing.sm) {
                    Rectangle()
                        .fill(theme.colors.accentTertiary)
                        .frame(width: Layout.targetWidth, height: Layout.targetLine)
                    Text(AnalyticsStrings.legendTarget(format.hours(goal)))
                }
            }
        }
        .chronoFont(.caption)
        .foregroundStyle(theme.colors.textSecondary)
        .accessibilityHidden(true)
    }

    // MARK: Chart

    private func date(_ day: DayKey) -> Date { day.noon(in: format.calendar) ?? .distantPast }

    private func hours(_ duration: Duration) -> Double { duration / .hours(1) }

    private func start(_ day: DayKey) -> Date { format.calendar.startOfDay(for: date(day)) }

    /// The span the chart shows: the first day's start to the end of the last.
    private var span: ClosedRange<Date> {
        let first = report.days.first.map { start($0.day) } ?? .distantPast
        let end = report.days.last.flatMap { $0.day.adding(days: 1) }.map(start) ?? first
        return first...max(first, end)
    }

    private func color(_ figure: AnalyticsReport.DayFigure) -> Color {
        let base = figure.reachedTarget ? theme.colors.accentPrimary : theme.colors.textMuted
        guard let day = hovered?.wrappedValue, day != figure.day else { return base }
        return base.opacity(Opacity.chartMuted)
    }

    private var chart: some View {
        Chart {
            ForEach(report.days, id: \.day) { figure in
                BarMark(
                    x: .value(AnalyticsStrings.legendTracked, date(figure.day), unit: .day),
                    y: .value(AnalyticsStrings.legendTracked, hours(figure.logged))
                )
                .foregroundStyle(color(figure))
            }
            // One rule per working day, from its start to the next: a step line that breaks at days off.
            ForEach(report.days.filter { $0.target > .zero }, id: \.day) { figure in
                RuleMark(
                    xStart: .value(AnalyticsStrings.target, start(figure.day)),
                    xEnd: .value(AnalyticsStrings.target, start(figure.day.adding(days: 1) ?? figure.day)),
                    y: .value(AnalyticsStrings.target, hours(figure.target))
                )
                .foregroundStyle(theme.colors.accentTertiary)
                .lineStyle(StrokeStyle(lineWidth: Layout.targetLine))
                .accessibilityHidden(true)
            }
        }
        .chartXScale(domain: span)
        .chartXAxis { xAxis }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine().foregroundStyle(theme.colors.borderSubtle)
                AxisValueLabel()
            }
        }
        .chartOverlay { proxy in hoverArea(proxy) }
        .environment(\.calendar, format.calendar)
        .environment(\.timeZone, format.calendar.timeZone)
        .environment(\.locale, format.locale)
        // One element with a role. The marks' own elements have none, and the days are read by the heatmap.
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel(AnalyticsStrings.trendTitle)
        .accessibilityValue(spokenCompliance)
    }

    /// "Days on target: 3 of 5"; the format is `dayTime`'s "label: value" (one catalog key for both).
    private var spokenCompliance: String {
        report.compliance.map {
            AnalyticsStrings.dayTime(
                AnalyticsStrings.daysOnTarget, AnalyticsStrings.compliance(count: $0.met, number: $0.of))
        } ?? ""
    }

    @AxisContentBuilder private var xAxis: some AxisContent {
        if report.days.count <= Layout.weekDays {
            AxisMarks(values: .stride(by: .day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.abbreviated))
            }
        } else {
            AxisMarks(values: .automatic(desiredCount: Layout.axisLabels)) { _ in
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
    }

    /// Follows the pointer over the plot and names the day under it (D7).
    @ViewBuilder private func hoverArea(_ proxy: ChartProxy) -> some View {
        if let hovered {
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let point):
                            let origin = proxy.plotFrame.map { geometry[$0].origin.x } ?? 0
                            hovered.wrappedValue = proxy.value(atX: point.x - origin, as: Date.self)
                                .map { DayKey($0, calendar: format.calendar) }
                        case .ended:
                            hovered.wrappedValue = nil
                        }
                    }
            }
        }
    }
}

/// The small "Save as Image" button of a chart card.
struct SaveImageButton: View {
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(AnalyticsStrings.saveImage, systemImage: AnalyticsSymbol.saveImage, action: action)
            .buttonStyle(.chronoIcon(size: .compact))
            .help(AnalyticsStrings.saveImage)
            .accessibilityIdentifier(identifier)
    }
}
