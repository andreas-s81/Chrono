import Charts
import ChronoCore
import ChronoDesign
import SwiftUI

/// The time by category as a donut and a list (spec analytics D8).
struct AnalyticsCategoryCard: View {
    private enum Layout {
        static let donut: CGFloat = 150
        static let hole = 0.64
        static let gap: Angle = .degrees(1.5)
        static let dot: CGFloat = 10
    }

    @Environment(\.chronoTheme) private var theme
    let report: AnalyticsReport
    let tags: [ChronoCore.Tag.ID: ChronoCore.Tag]
    let format: AnalyticsFormat
    var save: (() -> Void)?

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(AnalyticsStrings.categoryTitle).chronoFont(.sectionHeader)
                        Text(AnalyticsStrings.categorySubtitle)
                            .chronoFont(.caption)
                            .foregroundStyle(theme.colors.textSecondary)
                    }
                    Spacer()
                    if let save {
                        SaveImageButton(identifier: AnalyticsAccessibilityID.saveCategories, action: save)
                    }
                }
                if report.categories.isEmpty {
                    Text(AnalyticsStrings.emptyTitle)
                        .chronoFont(.body)
                        .foregroundStyle(theme.colors.textMuted)
                        .frame(maxWidth: .infinity, minHeight: Layout.donut, maxHeight: .infinity)
                } else {
                    HStack(spacing: Spacing.xxxl) {
                        donut
                        rows
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .accessibilityIdentifier(AnalyticsAccessibilityID.categories)
    }

    private func color(_ kind: AnalyticsReport.Category.Kind) -> Color {
        switch kind {
        case .tag(let id):
            Color(BlockSurface.color(tagHex: tags[id]?.colorHex, in: theme))
        case .noTag: theme.colors.textMuted
        case .other: theme.colors.textMuted.opacity(Opacity.chartMuted)
        }
    }

    private func name(_ kind: AnalyticsReport.Category.Kind) -> String {
        switch kind {
        case .tag(let id): tags[id]?.name ?? SharedStrings.noValue
        case .noTag: AnalyticsStrings.noTag
        case .other: AnalyticsStrings.other
        }
    }

    private var donut: some View {
        Chart(report.categories) { category in
            SectorMark(
                angle: .value(AnalyticsStrings.total, category.duration / .seconds(1)),
                innerRadius: .ratio(Layout.hole), angularInset: Layout.gap.degrees
            )
            .foregroundStyle(color(category.kind))
            .accessibilityHidden(true)
        }
        .chartLegend(.hidden)
        .frame(width: Layout.donut, height: Layout.donut)
        .overlay {
            VStack(spacing: 0) {
                Text(format.total(report.total)).chronoFont(.monoCaption)
                Text(AnalyticsStrings.total)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textMuted)
            }
        }
        .accessibilityHidden(true)
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            ForEach(report.categories) { category in
                HStack(spacing: Spacing.md) {
                    Circle().fill(color(category.kind)).frame(width: Layout.dot, height: Layout.dot)
                    Text(name(category.kind)).chronoFont(.body).lineLimit(1)
                    Spacer(minLength: Spacing.md)
                    Text(format.total(category.duration))
                        .chronoFont(.monoCaption)
                        .foregroundStyle(theme.colors.textSecondary)
                    Text(format.percent(whole: category.percent))
                        .chronoFont(.monoCaption)
                        .foregroundStyle(theme.colors.textMuted)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isStaticText)
                .accessibilityLabel(
                    AnalyticsStrings.spokenCategory(
                        name(category.kind), time: format.total(category.duration),
                        share: format.percent(whole: category.percent)))
            }
        }
    }
}
