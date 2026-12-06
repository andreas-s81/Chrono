import ChronoCore
import ChronoDesign
import SwiftUI

/// Active days, weekly target, distribution and core window (spec schedule D2–D5).
struct WorkweekCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable var model: ScheduleScreenViewModel

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                ScheduleCardHeader(
                    symbol: ScheduleSymbol.workweek, title: ScheduleStrings.workweekTitle,
                    subtitle: ScheduleStrings.workweekSubtitle)
                days
                ScheduleDivider()
                WeeklyTargetSection(model: model)
                ScheduleDivider()
                distribution
                ScheduleDivider()
                CoreWindowSection(window: $model.draft.coreWindow, calendar: model.calendar)
            }
        }
    }

    private var days: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text(ScheduleStrings.activeDays)
                    .chronoFont(.bodyEmphasis)
                    .foregroundStyle(theme.colors.textPrimary)
                Spacer(minLength: Spacing.md)
                Text(model.daysSummary(locale: locale))
                    .chronoFont(.monoCaption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            HStack(spacing: Spacing.sm) {
                ForEach(model.weekdays, id: \.self) { day in
                    DayChip(day: day, model: model)
                }
            }
        }
    }

    private var distribution: some View {
        ScheduleRow(title: ScheduleStrings.distributionTitle, detail: ScheduleStrings.distributionSubtitle) {
            ChronoSegmentedControl(
                ScheduleStrings.distributionTitle, selection: isFlexible, options: [false, true]
            ) { flexible in
                flexible
                    ? ScheduleStrings.flexible
                    : ScheduleStrings.even(WorkweekRules.averageDay(of: model.draft), locale: locale)
            }
            .accessibilityIdentifier(ScheduleAccessibilityID.distribution)
        }
    }

    private var isFlexible: Binding<Bool> {
        Binding(
            get: { model.draft.isFlexible },
            set: { model.draft.setFlexible($0, firstWeekday: model.calendar.firstWeekday) })
    }
}

/// One weekday: a click switches it on or off. In Flexible, an active day opens its hours.
private struct DayChip: View {
    @Environment(\.locale) private var locale
    let day: Weekday
    @Bindable var model: ScheduleScreenViewModel
    @State private var isEditing = false

    private var isActive: Bool { model.draft.activeDays.contains(day) }
    private var hours: Duration { model.dailyHours[day] ?? .zero }

    private var value: String {
        isActive ? ScheduleStrings.decimal(hours, locale: locale) : ScheduleStrings.off
    }

    var body: some View {
        Button {
            if isActive && model.draft.isFlexible {
                isEditing = true
            } else {
                model.draft.setActive(day, !isActive)
            }
        } label: {
            ScheduleTile(
                title: model.calendar.shortStandaloneWeekdaySymbols[day.rawValue - 1], value: value,
                isSelected: isActive)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.calendar.standaloneWeekdaySymbols[day.rawValue - 1])
        .accessibilityValue(value)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier(ScheduleAccessibilityID.day(day))
        .popover(isPresented: $isEditing) { editor }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Stepper(value: halfHours, in: DayChip.range) {
                Text(ScheduleStrings.decimal(hours, locale: locale))
                    .chronoFont(.metric)
            }
            .accessibilityLabel(model.calendar.standaloneWeekdaySymbols[day.rawValue - 1])
            Button(ScheduleStrings.dayOff) {
                model.draft.setActive(day, false)
                isEditing = false
            }
            .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
        }
        .padding(Spacing.xl)
    }

    private static let range =
        Int(
            ScheduleLimits.dailyTarget.lowerBound / ScheduleLimits.targetStep)...Int(
            ScheduleLimits.dailyTarget.upperBound / ScheduleLimits.targetStep)

    private var halfHours: Binding<Int> {
        Binding(
            get: { Int(hours / ScheduleLimits.targetStep) },
            set: { model.draft.setHours(ScheduleLimits.targetStep * $0, for: day) })
    }
}

/// The weekly target with its ▲▼ stepper and the presets (D3, D4).
private struct WeeklyTargetSection: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable var model: ScheduleScreenViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            ScheduleRow(title: ScheduleStrings.weeklyHoursTitle, detail: ScheduleStrings.weeklyHoursSubtitle) {
                value
                stepButton(ScheduleSymbol.more, ScheduleStrings.moreHours, up: true)
                stepButton(ScheduleSymbol.fewer, ScheduleStrings.fewerHours, up: false)
            }
            HStack(spacing: Spacing.md) {
                Text(SharedStrings.quickPresets)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                Spacer(minLength: Spacing.md)
                ForEach(ScheduleLimits.weeklyPresets, id: \.self) { preset in
                    presetButton(preset)
                }
            }
        }
    }

    private var value: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Text(ScheduleStrings.hours(model.draft.weeklyTarget, locale: locale))
                .chronoFont(.metric)
                .foregroundStyle(theme.colors.textPrimary)
            Text(ScheduleStrings.hoursUnit)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier(ScheduleAccessibilityID.weeklyValue)
    }

    private func stepButton(_ symbol: String, _ label: String, up: Bool) -> some View {
        Button {
            model.draft.stepWeeklyTarget(up: up)
        } label: {
            Image(systemName: symbol)
        }
        .buttonStyle(ChronoIconButtonStyle())
        .accessibilityLabel(label)
    }

    private func presetButton(_ preset: Duration) -> some View {
        let isSelected = preset == model.draft.weeklyTarget
        return Button(ScheduleStrings.decimal(preset, locale: locale)) {
            model.draft.weeklyTarget = preset
        }
        .buttonStyle(ChronoButtonStyle(isSelected ? .primary : .secondary))
        .accessibilityLabel(ScheduleStrings.spoken(preset, locale: locale))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(ScheduleAccessibilityID.preset(preset))
    }
}
