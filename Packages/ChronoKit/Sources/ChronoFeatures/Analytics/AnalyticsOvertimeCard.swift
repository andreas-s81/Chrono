import Charts
import ChronoCore
import ChronoDesign
import SwiftUI

/// The overtime balance and its last twelve months (spec analytics D19–D24): the total, a chart from a zero line, and
/// a ledger table in decimal hours. The range picker doesn't change it.
struct AnalyticsOvertimeCard: View {
    private enum Layout {
        static let chartHeight: CGFloat = 200
        static let chartMinWidth: CGFloat = 420
        static let tableWidth: CGFloat = 380
        static let zeroLine: CGFloat = 1
    }

    @Environment(\.chronoTheme) private var theme
    let overtime: OvertimeReport
    let format: AnalyticsFormat
    var save: (() -> Void)?
    /// The bar under the pointer; a saved image has none.
    @State private var hovered: DayKey?

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                header
                // Side by side where the card is wide enough, the table under the chart otherwise (D19).
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Spacing.xl) {
                        chart.frame(minWidth: Layout.chartMinWidth)
                        table.frame(width: Layout.tableWidth)
                    }
                    VStack(alignment: .leading, spacing: Spacing.lg) {
                        chart
                        table
                    }
                }
            }
        }
        .accessibilityIdentifier(AnalyticsAccessibilityID.overtime)
    }

    private var months: [MonthOvertime] { overtime.breakdown.months }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(AnalyticsStrings.overtimeTitle).chronoFont(.sectionHeader)
                Text(hoverText ?? AnalyticsStrings.overtimeSubtitle)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: Spacing.xs) {
                Text(format.overtimeTotal(overtime.total))
                    .chronoFont(.metric)
                    .foregroundStyle(theme.colors.textPrimary)
                    .accessibilityIdentifier(AnalyticsAccessibilityID.overtimeTotal)
                if overtime.seed != .zero {
                    Text(AnalyticsStrings.overtimeSeed(format.overtimeTotal(overtime.seed)))
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.textSecondary)
                }
            }
            if let save {
                SaveImageButton(identifier: AnalyticsAccessibilityID.saveOvertime, action: save)
            }
        }
    }

    private var hoverText: String? {
        guard let hovered, let month = months.first(where: { $0.firstDay == hovered }) else { return nil }
        return AnalyticsStrings.dayTime(format.month(hovered, width: .full), value(month))
    }

    private func value(_ month: MonthOvertime) -> String {
        month.tally.map { format.ledgerOvertime($0.overtime) } ?? SharedStrings.noValue
    }

    // MARK: Chart

    private func date(_ first: DayKey) -> Date { first.noon(in: format.calendar) ?? .distantPast }

    private func hours(_ duration: Duration) -> Double { duration / .hours(1) }

    private func color(_ tally: OvertimeTally, _ first: DayKey) -> Color {
        let base = tally.overtime >= .zero ? theme.colors.accentPrimary : theme.colors.textMuted
        guard let hovered, hovered != first else { return base }
        return base.opacity(Opacity.chartMuted)
    }

    private var chart: some View {
        Chart {
            RuleMark(y: .value(AnalyticsStrings.overtimeTitle, 0))
                .foregroundStyle(theme.colors.textMuted)
                .lineStyle(StrokeStyle(lineWidth: Layout.zeroLine))
            ForEach(months) { month in
                if let tally = month.tally {
                    BarMark(
                        x: .value(AnalyticsStrings.month, date(month.firstDay), unit: .month),
                        y: .value(AnalyticsStrings.overtimeTitle, hours(tally.overtime))
                    )
                    .foregroundStyle(color(tally, month.firstDay))
                }
            }
        }
        .chartXScale(domain: span)
        .chartXAxis {
            AxisMarks(values: months.map { date($0.firstDay) }) { value in
                AxisValueLabel(centered: true) {
                    if let day = value.as(Date.self) {
                        Text(format.month(DayKey(day, calendar: format.calendar), width: .axis))
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine().foregroundStyle(theme.colors.borderSubtle)
                AxisValueLabel()
            }
        }
        .chartOverlay { proxy in hoverArea(proxy) }
        .frame(height: Layout.chartHeight)
        .overlay {
            if overtime.through == nil {
                Text(AnalyticsStrings.overtimeEmpty)
                    .chronoFont(.body)
                    .foregroundStyle(theme.colors.textMuted)
            }
        }
        .environment(\.calendar, format.calendar)
        .environment(\.timeZone, format.calendar.timeZone)
        .environment(\.locale, format.locale)
        // One element with a role, as the trend: the marks' own elements have none (D22).
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel(AnalyticsStrings.overtimeChart)
        .accessibilityValue(spokenMonths)
        .accessibilityIdentifier(AnalyticsAccessibilityID.overtimeChart)
    }

    /// From the first month's start to the end of the last.
    private var span: ClosedRange<Date> {
        let calendar = format.calendar
        guard let first = months.first?.firstDay.noon(in: calendar), let last = months.last?.firstDay.noon(in: calendar)
        else { return Date.distantPast...Date.distantPast }
        let start = calendar.dateInterval(of: .month, for: first)?.start ?? first
        let end = calendar.dateInterval(of: .month, for: last)?.end ?? last
        return start...end
    }

    private var spokenMonths: String {
        AnalyticsStrings.spokenMonths(
            months.compactMap { month in
                month.tally.map {
                    "\(format.month(month.firstDay, width: .full)) \(format.ledgerOvertime($0.overtime))"
                }
            }, locale: format.locale)
    }

    /// Follows the pointer over the plot and names the month under it.
    private func hoverArea(_ proxy: ChartProxy) -> some View {
        GeometryReader { geometry in
            Rectangle()
                .fill(.clear)
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point):
                        let origin = proxy.plotFrame.map { geometry[$0].origin.x } ?? 0
                        hovered = proxy.value(atX: point.x - origin, as: Date.self).map {
                            let day = DayKey($0, calendar: format.calendar)
                            return DayKey(year: day.year, month: day.month, day: 1)
                        }
                    case .ended:
                        hovered = nil
                    }
                }
        }
    }

    // MARK: Table

    private var table: some View {
        Grid(alignment: .trailing, horizontalSpacing: Spacing.lg, verticalSpacing: Spacing.sm) {
            GridRow {
                Text(AnalyticsStrings.month).gridColumnAlignment(.leading)
                Text(AnalyticsStrings.logged)
                Text(AnalyticsStrings.target)
                Text(AnalyticsStrings.overtimeTitle)
            }
            .chronoFont(.label)
            .foregroundStyle(theme.colors.textSecondary)
            if overtime.seed != .zero {
                row(AnalyticsStrings.beforeChrono, logged: nil, target: nil, overtime: overtime.seed)
            }
            if let earlier = overtime.breakdown.earlier {
                row(
                    AnalyticsStrings.earlier, logged: earlier.logged, target: earlier.target, overtime: earlier.overtime
                )
            }
            ForEach(months) { month in
                row(
                    format.month(month.firstDay, width: .table), logged: month.tally?.logged,
                    target: month.tally?.target, overtime: month.tally?.overtime)
            }
            Divider().gridCellUnsizedAxes(.horizontal)
            row(AnalyticsStrings.total, logged: nil, target: nil, overtime: overtime.total, isTotal: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AnalyticsAccessibilityID.overtimeTable)
    }

    private func row(
        _ name: String, logged: Duration?, target: Duration?, overtime: Duration?, isTotal: Bool = false
    ) -> some View {
        GridRow {
            Text(name)
                .chronoFont(isTotal ? .bodyEmphasis : .body)
                .foregroundStyle(theme.colors.textPrimary)
                .gridColumnAlignment(.leading)
            Text(logged.map(format.ledger) ?? SharedStrings.noValue)
            Text(target.map(format.ledger) ?? SharedStrings.noValue)
            Text(overtime.map(format.ledgerOvertime) ?? SharedStrings.noValue)
                .foregroundStyle(isTotal ? theme.colors.textPrimary : theme.colors.textSecondary)
        }
        .chronoFont(.monoCaption)
        .foregroundStyle(theme.colors.textSecondary)
        .accessibilityElement(children: .combine)
    }
}
