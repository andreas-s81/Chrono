import ChronoCore
import ChronoDesign
import SwiftUI

/// The Workweek Schedule dialog (spec schedule D32): active days, weekly target, distribution and core window, stored
/// together with Apply.
struct WorkweekDialog: View {
    @Environment(\.locale) private var locale
    @Bindable var editor: WorkweekEditor

    var body: some View {
        SettingsDialog(
            title: ScheduleStrings.workweekScheduleTitle, subtitle: ScheduleStrings.workweekDialogSubtitle,
            note: editor.failure ?? editor.footer(locale: locale),
            isNoteAWarning: editor.failure != nil || editor.issue != nil, canApply: editor.canApply,
            apply: editor.apply
        ) {
            days
            CardDivider()
            WeeklyTargetSection(editor: editor)
            CardDivider()
            distribution
            CardDivider()
            CoreWindowSection(window: $editor.value.coreWindow, calendar: editor.calendar)
        }
    }

    private var days: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(ScheduleStrings.activeDays)
                .chronoFont(.bodyEmphasis)
            HStack(spacing: Spacing.sm) {
                ForEach(editor.weekdays, id: \.self) { day in
                    DayChip(day: day, editor: editor)
                }
            }
        }
    }

    private var distribution: some View {
        SettingRow(title: ScheduleStrings.distributionTitle, detail: ScheduleStrings.distributionSubtitle) {
            ChronoSegmentedControl(
                ScheduleStrings.distributionTitle, selection: isFlexible, options: [false, true]
            ) { flexible in
                flexible
                    ? ScheduleStrings.flexible
                    : ScheduleStrings.even(WorkweekRules.averageDay(of: editor.value), locale: locale)
            }
            .accessibilityIdentifier(ScheduleAccessibilityID.distribution)
        }
    }

    private var isFlexible: Binding<Bool> {
        Binding(
            get: { editor.value.isFlexible },
            set: { editor.value.setFlexible($0, firstWeekday: editor.calendar.firstWeekday) })
    }
}

/// One weekday: a click switches it on or off. In Flexible, an active day opens its hours.
private struct DayChip: View {
    @Environment(\.locale) private var locale
    let day: Weekday
    @Bindable var editor: WorkweekEditor
    @State private var isEditing = false

    private var isActive: Bool { editor.value.activeDays.contains(day) }
    private var hours: Duration { editor.dailyHours[day] ?? .zero }
    private var name: String { editor.calendar.standaloneWeekdaySymbols[day.rawValue - 1] }

    private var value: String {
        isActive ? ScheduleStrings.decimal(hours, locale: locale) : ScheduleStrings.off
    }

    var body: some View {
        Button {
            if isActive && editor.value.isFlexible {
                isEditing = true
            } else {
                editor.value.setActive(day, !isActive)
            }
        } label: {
            ChoiceTile(
                title: editor.calendar.shortStandaloneWeekdaySymbols[day.rawValue - 1], value: value,
                isSelected: isActive)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityValue(value)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier(ScheduleAccessibilityID.day(day))
        .popover(isPresented: $isEditing) { hoursEditor }
    }

    private var hoursEditor: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Stepper(value: halfHours, in: DayChip.range) {
                Text(ScheduleStrings.decimal(hours, locale: locale))
                    .chronoFont(.metric)
            }
            .accessibilityLabel(name)
            Button(ScheduleStrings.dayOff) {
                editor.value.setActive(day, false)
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
            set: { editor.value.setHours(ScheduleLimits.targetStep * $0, for: day) })
    }
}

/// The weekly target with its ▲▼ stepper and the presets (D3, D4).
private struct WeeklyTargetSection: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable var editor: WorkweekEditor

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            SettingRow(title: ScheduleStrings.weeklyHoursTitle, detail: ScheduleStrings.weeklyHoursSubtitle) {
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
            Text(SharedStrings.hours(editor.value.weeklyTarget, locale: locale))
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
            editor.value.stepWeeklyTarget(up: up)
        } label: {
            Image(systemName: symbol)
        }
        .buttonStyle(ChronoIconButtonStyle())
        .accessibilityLabel(label)
    }

    private func presetButton(_ preset: Duration) -> some View {
        let isSelected = preset == editor.value.weeklyTarget
        return Button(ScheduleStrings.decimal(preset, locale: locale)) {
            editor.value.weeklyTarget = preset
        }
        .buttonStyle(ChronoButtonStyle(isSelected ? .primary : .secondary))
        .accessibilityLabel(ScheduleStrings.spoken(preset, locale: locale))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(ScheduleAccessibilityID.preset(preset))
    }
}
