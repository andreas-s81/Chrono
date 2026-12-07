import ChronoCore
import ChronoDesign
import SwiftUI

/// "Workweek & Capacity" (spec schedule D32): what is stored, as one line and the seven days, and Configure, which opens
/// the Workweek Schedule dialog.
struct WorkweekCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable var model: ScheduleScreenViewModel

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                CardHeader(
                    symbol: ScheduleSymbol.workweek, title: ScheduleStrings.workweekTitle,
                    subtitle: ScheduleStrings.workweekSubtitle)
                SettingRow(title: ScheduleStrings.workweekScheduleTitle, detail: model.workweekLine(locale: locale)) {
                    Button(ScheduleStrings.configure) { model.configureWorkweek() }
                        .buttonStyle(ChronoButtonStyle(.secondary))
                        .accessibilityIdentifier(ScheduleAccessibilityID.workweekConfigure)
                }
                days
            }
        }
        .sheet(item: $model.workweekEditor) { editor in
            WorkweekDialog(editor: editor)
        }
    }

    private var days: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: Spacing.sm) {
                ForEach(model.weekdays, id: \.self) { day in
                    let isActive = model.settings.activeDays.contains(day)
                    let value =
                        isActive
                        ? ScheduleStrings.decimal(model.dailyHours[day] ?? .zero, locale: locale) : ScheduleStrings.off
                    ChoiceTile(
                        title: model.calendar.shortStandaloneWeekdaySymbols[day.rawValue - 1], value: value,
                        isSelected: isActive
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(model.calendar.standaloneWeekdaySymbols[day.rawValue - 1])
                    .accessibilityValue(value)
                }
            }
            Text(ScheduleStrings.activeDayCount(model.settings.activeDays.count))
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
        }
    }
}
