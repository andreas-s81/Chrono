import ChronoCore
import ChronoDesign
import SwiftUI

/// The four capacity tiles, computed from the draft (spec schedule "Right column", D8).
struct CapacityCard: View {
    @Environment(\.locale) private var locale
    let summary: CapacitySummary
    let calendar: Calendar

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                ScheduleCardHeader(
                    symbol: ScheduleSymbol.capacity, title: ScheduleStrings.capacityTitle,
                    subtitle: ScheduleStrings.capacitySubtitle)
                Grid(horizontalSpacing: Spacing.md, verticalSpacing: Spacing.md) {
                    GridRow {
                        CapacityTile(
                            title: ScheduleStrings.weeklyTarget,
                            value: summary.weeklyTarget.formatted(DurationFormat.hoursAndMinutes.locale(locale)),
                            detail: ScheduleStrings.activeDayCount(summary.activeDayCount))
                        CapacityTile(
                            title: ScheduleStrings.dailyPace,
                            value: ScheduleStrings.pace(summary.dailyPace, locale: locale),
                            detail: summary.isEven
                                ? ScheduleStrings.evenAllocation : ScheduleStrings.flexibleAllocation)
                    }
                    GridRow {
                        CapacityTile(
                            title: ScheduleStrings.nextHoliday, value: nextHoliday, detail: nextHolidayDetail)
                        CapacityTile(
                            title: ScheduleStrings.dailyRest,
                            value: summary.dailyRest.formatted(DurationFormat.compact.locale(locale)),
                            detail: ScheduleStrings.totalBreaks)
                    }
                }
            }
        }
    }

    private var nextHoliday: String {
        guard let date = summary.nextHoliday?.holiday.day.noon(in: calendar) else { return ScheduleStrings.none }
        var style = Date.FormatStyle(locale: locale).month(.abbreviated).day()
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }

    private var nextHolidayDetail: String {
        guard let next = summary.nextHoliday, let week = summary.nextHolidayWeek else {
            return ScheduleStrings.noHolidayRegion
        }
        return ScheduleStrings.week(week, removed: next.removed, locale: locale)
    }
}

private struct CapacityTile: View {
    @Environment(\.chronoTheme) private var theme
    let title: String
    let value: String
    let detail: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.xl, style: .continuous)
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
                .chronoFont(.label)
                .foregroundStyle(theme.colors.textSecondary)
            Text(value)
                .chronoFont(.metric)
                .foregroundStyle(theme.colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Scaling.minimum)
            Text(detail)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.colors.surfaceLow, in: shape)
        .overlay(shape.strokeBorder(theme.colors.borderSubtle))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, value, detail].joined(separator: ", "))
        .accessibilityAddTraits(.isStaticText)
    }

    private enum Scaling {
        static let minimum: CGFloat = 0.7
    }
}
