import ChronoCore
import ChronoDesign
import SwiftUI

/// The strip under the header (spec schedule "Screens"): what the draft adds up to, as weekly target, pace, active
/// days and the overtime balance, then the next holiday. It previews a change before Save.
struct SettingsSummaryStrip: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: ScheduleScreenViewModel

    private var summary: CapacitySummary { model.capacity }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xl) {
                figures
                Spacer(minLength: Spacing.md)
                holiday
            }
            VStack(alignment: .leading, spacing: Spacing.sm) {
                figures
                holiday
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .background(theme.colors.surfaceLow, in: shape)
        .overlay(shape.strokeBorder(theme.colors.borderSubtle))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(ScheduleAccessibilityID.summary)
    }

    private var figures: some View {
        HStack(spacing: Spacing.xl) {
            figure(
                ScheduleStrings.summaryWeekly,
                summary.weeklyTarget.formatted(DurationFormat.hoursAndMinutes.locale(locale)))
            figure(ScheduleStrings.summaryPace, ScheduleStrings.pace(summary.dailyPace, locale: locale), accent: true)
            figure(ScheduleStrings.summaryActive, ScheduleStrings.activeDayCount(summary.activeDayCount))
            figure(ScheduleStrings.overtimeTitle, ScheduleStrings.signed(model.overtimeTotal, locale: locale))
        }
        .fixedSize()
    }

    private func figure(_ title: String, _ value: String, accent: Bool = false) -> some View {
        HStack(spacing: Spacing.sm) {
            Text(title)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
            Text(value)
                .chronoFont(.monoCaption)
                .foregroundStyle(accent ? theme.colors.accentPrimary : theme.colors.textPrimary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }

    private var holiday: some View {
        HStack(spacing: Spacing.sm) {
            Circle()
                .fill(theme.colors.accentPrimary)
                .frame(width: Spacing.sm, height: Spacing.sm)
                .accessibilityHidden(true)
            Text(ScheduleStrings.summaryNextHoliday)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
            Text(nextHoliday)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textPrimary)
        }
        .fixedSize()
        .help(nextHolidayDetail)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }

    /// "25 Dec · Christmas Day", or "None".
    private var nextHoliday: String {
        guard let next = summary.nextHoliday, let date = next.holiday.day.noon(in: model.calendar) else {
            return ScheduleStrings.none
        }
        var style = Date.FormatStyle(locale: locale).month(.abbreviated).day()
        style.timeZone = model.calendar.timeZone
        return DayOffStrings.joined(date.formatted(style), next.holiday.name)
    }

    /// "Week 52, −8h" or "No holidays chosen", as a tooltip.
    private var nextHolidayDetail: String {
        guard let next = summary.nextHoliday, let week = summary.nextHolidayWeek else {
            return ScheduleStrings.noHolidayRegion
        }
        return ScheduleStrings.week(week, removed: next.removed, locale: locale)
    }
}

/// The tabs under the summary strip: a segmented bar of symbol and name, drawn in the theme's tokens.
struct SettingsTabBar: View {
    @Environment(\.chronoTheme) private var theme
    @Binding var selection: SettingsTab

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
        HStack(spacing: Spacing.xs) {
            ForEach(SettingsTab.allCases, id: \.self, content: tab)
        }
        .padding(Spacing.xs)
        .background(theme.colors.surfaceDim, in: shape)
        .overlay(shape.strokeBorder(theme.colors.borderSubtle))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(ScheduleStrings.tabsLabel)
    }

    private func tab(_ tab: SettingsTab) -> some View {
        let isSelected = tab == selection
        let shape = RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
        return Button {
            selection = tab
        } label: {
            HStack(spacing: Spacing.sm) {
                Image(systemName: ScheduleSymbol.tab(tab))
                    .foregroundStyle(isSelected ? theme.colors.accentPrimary : theme.colors.textSecondary)
                    .accessibilityHidden(true)
                Text(ScheduleStrings.tab(tab))
                    .chronoFont(isSelected ? .bodyEmphasis : .body)
                    .foregroundStyle(isSelected ? theme.colors.textPrimary : theme.colors.textSecondary)
                    .lineLimit(1)
            }
            .padding(.vertical, Spacing.md)
            .padding(.horizontal, Spacing.sm)
            .frame(maxWidth: .infinity)
            .background(isSelected ? theme.colors.surfaceHigh : Color.clear, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ScheduleStrings.tab(tab))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(ScheduleAccessibilityID.tab(tab))
    }
}
