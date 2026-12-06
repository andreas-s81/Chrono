import ChronoCore
import ChronoDesign
import SwiftUI

/// Twelve weeks of days, shaded by the time logged, with the current streak (spec analytics D10, D11).
struct AnalyticsHeatmapCard: View {
    private enum Layout {
        static let cell: CGFloat = 16
        static let gap: CGFloat = 3
        static let labelWidth: CGFloat = 14
        /// How far the streak's text moves toward the primary text colour.
        static let textLift = 0.3
    }

    @Environment(\.chronoTheme) private var theme
    let report: AnalyticsReport
    let format: AnalyticsFormat
    var save: (() -> Void)?

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(AnalyticsStrings.heatmapTitle).chronoFont(.sectionHeader)
                        Text(AnalyticsStrings.lastWeeks(count: report.heatmap.count))
                            .chronoFont(.caption)
                            .foregroundStyle(theme.colors.textSecondary)
                    }
                    Spacer()
                    streak
                    if let save {
                        SaveImageButton(identifier: AnalyticsAccessibilityID.saveHeatmap, action: save)
                    }
                }
                HStack(alignment: .bottom, spacing: Spacing.xxxl) {
                    grid
                    Spacer(minLength: 0)
                    scale
                }
            }
        }
        .accessibilityIdentifier(AnalyticsAccessibilityID.heatmap)
    }

    private var streakText: String {
        report.streak.reachedLimit
            ? AnalyticsStrings.streakAtLimit(count: report.streak.days)
            : AnalyticsStrings.streak(count: report.streak.days)
    }

    private var streak: some View {
        Label(streakText, systemImage: AnalyticsSymbol.streak)
            .chronoFont(.monoCaption)
            // Lifted toward the text colour: the accent on its own tint is 4.1:1, under the audit's 4.5:1.
            .foregroundStyle(theme.colors.accentPrimary.mix(with: theme.colors.textPrimary, by: Layout.textLift))
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.xs)
            .background(theme.colors.accentPrimary.tintFill, in: Capsule())
            .overlay(Capsule().strokeBorder(theme.colors.accentPrimary.tintBorder))
            .accessibilityIdentifier(AnalyticsAccessibilityID.streak)
    }

    private var rowCount: Int { report.heatmap.map(\.count).max() ?? 0 }

    private var grid: some View {
        Grid(horizontalSpacing: Layout.gap, verticalSpacing: Layout.gap) {
            ForEach(0..<rowCount, id: \.self) { row in
                GridRow {
                    Text(row.isMultiple(of: 2) ? format.weekdayInitial(row: row) : "")
                        .chronoFont(.micro)
                        .foregroundStyle(theme.colors.textMuted)
                        .frame(width: Layout.labelWidth)
                        .accessibilityHidden(true)
                    ForEach(report.heatmap.indices, id: \.self) { week in
                        cell(report.heatmap[week][row])
                    }
                }
            }
        }
    }

    @ViewBuilder private func cell(_ cell: AnalyticsReport.HeatmapCell?) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
        if let cell {
            shape
                .fill(Color(HeatmapScale.fill(step: cell.level, in: theme)))
                .frame(width: Layout.cell, height: Layout.cell)
                .help(AnalyticsStrings.dayTime(format.monthDay(cell.day), format.total(cell.logged)))
                .accessibilityElement()
                .accessibilityAddTraits(.isImage)
                .accessibilityLabel(AnalyticsStrings.dayTime(format.spokenDay(cell.day), format.total(cell.logged)))
        } else {
            Color.clear.frame(width: Layout.cell, height: Layout.cell).accessibilityHidden(true)
        }
    }

    private var scale: some View {
        HStack(spacing: Spacing.sm) {
            Text(AnalyticsStrings.less)
            ForEach(0..<HeatmapScale.stepCount, id: \.self) { step in
                RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                    .fill(Color(HeatmapScale.fill(step: step, in: theme)))
                    .frame(width: Layout.cell, height: Layout.cell)
            }
            Text(AnalyticsStrings.more)
        }
        .chronoFont(.caption)
        .foregroundStyle(theme.colors.textMuted)
        .accessibilityHidden(true)
    }
}
