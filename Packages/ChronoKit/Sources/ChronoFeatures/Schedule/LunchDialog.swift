import ChronoCore
import ChronoDesign
import SwiftUI

/// The Lunch Deduction dialog (spec schedule D33): the rule's switch, threshold and length chips, Ask first or
/// Auto-deduct, and when the break starts in a default workday; stored with Apply.
struct LunchDialog: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable var editor: LunchEditor

    var body: some View {
        SettingsDialog(
            title: ScheduleStrings.lunchTitle, subtitle: ScheduleStrings.lunchSubtitle,
            note: editor.failure ?? editor.info(locale: locale),
            isNoteAWarning: editor.failure != nil || editor.issue != nil, canApply: editor.canApply,
            apply: editor.apply
        ) {
            Toggle(ScheduleStrings.lunchEnable, isOn: $editor.rule.isEnabled)
                .toggleStyle(.switch)
                .chronoFont(.bodyEmphasis)
                .accessibilityIdentifier(ScheduleAccessibilityID.lunchEnabled)
            VStack(alignment: .leading, spacing: Spacing.xl) {
                chips(
                    ScheduleStrings.lunchAfter, editor.thresholds, selection: $editor.rule.threshold,
                    label: { ScheduleStrings.decimal($0, locale: locale) },
                    identifier: ScheduleAccessibilityID.lunchThreshold)
                chips(
                    ScheduleStrings.lunchDuration, editor.deductions, selection: $editor.rule.deduction,
                    label: { ScheduleStrings.compact($0, locale: locale) },
                    identifier: ScheduleAccessibilityID.lunchDeduction)
                mode
                start
            }
            .disabled(!editor.rule.isEnabled)
        }
    }

    private func chips(
        _ title: String, _ values: [Duration], selection: Binding<Duration>, label: @escaping (Duration) -> String,
        identifier: @escaping (Duration) -> String
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(title)
                .chronoFont(.bodyEmphasis)
            HStack(spacing: Spacing.sm) {
                ForEach(values, id: \.self) { value in
                    let isSelected = value == selection.wrappedValue
                    Button(label(value)) { selection.wrappedValue = value }
                        .buttonStyle(ChronoButtonStyle(isSelected ? .primary : .secondary))
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .accessibilityIdentifier(identifier(value))
                }
            }
        }
    }

    private var mode: some View {
        HStack(spacing: Spacing.md) {
            Text(ScheduleStrings.lunchWhen)
                .chronoFont(.bodyEmphasis)
            Spacer(minLength: Spacing.md)
            ChronoSegmentedControl(
                ScheduleStrings.lunchWhen, selection: $editor.rule.mode, options: LunchMode.allCases
            ) { ScheduleStrings.lunchMode($0) }
            .fixedSize()
            .accessibilityIdentifier(ScheduleAccessibilityID.lunchMode)
        }
    }

    private var start: some View {
        Picker(ScheduleStrings.lunchStart, selection: $editor.rule.start) {
            ForEach(
                Array(stride(from: 0, to: ScheduleLimits.minutesPerDay, by: ScheduleLimits.timeStepMinutes)),
                id: \.self
            ) { minutes in
                Text(TimeOfDayFormat.text(TimeOfDay(minutes: minutes), calendar: editor.calendar, locale: locale))
                    .tag(TimeOfDay(minutes: minutes))
            }
        }
        .fixedSize()
        .accessibilityIdentifier(ScheduleAccessibilityID.lunchStart)
    }
}
