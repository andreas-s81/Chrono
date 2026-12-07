import ChronoCore
import ChronoDesign
import SwiftUI

/// "Automatic Breaks & Ergonomics" (spec schedule D6–D10, D14).
struct AutomationCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @Bindable var model: ScheduleScreenViewModel
    @State private var isConfiguringLunch = false

    /// System Settings › Notifications.
    static let notificationSettings = "x-apple.systempreferences:com.apple.Notifications-Settings.extension"

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                header
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    lunch
                    CardDivider()
                    idle
                    CardDivider()
                    rhythm
                }
                .disabled(!model.draft.automation.isEnabled)
                if model.showsPermissionRow { permission }
            }
        }
    }

    private var header: some View {
        CardHeader(
            symbol: ScheduleSymbol.automation, title: ScheduleStrings.automationTitle,
            subtitle: ScheduleStrings.automationSubtitle
        ) {
            Toggle(ScheduleStrings.automationTitle, isOn: $model.draft.automation.isEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .accessibilityIdentifier(ScheduleAccessibilityID.automation)
        }
    }

    private var lunch: some View {
        SettingRow(
            title: ScheduleStrings.lunchTitle,
            detail: ScheduleStrings.lunchSummary(model.draft.automation.lunch, locale: locale)
        ) {
            Button(ScheduleStrings.configure) { isConfiguringLunch = true }
                .buttonStyle(ChronoButtonStyle(.secondary))
                .popover(isPresented: $isConfiguringLunch) {
                    LunchEditor(rule: $model.draft.automation.lunch, calendar: model.calendar)
                }
        }
    }

    private var idle: some View {
        SettingRow(title: ScheduleStrings.idleTitle, detail: ScheduleStrings.idleSubtitle) {
            Picker(ScheduleStrings.idleTitle, selection: $model.draft.automation.idleThreshold) {
                ForEach(IdleThreshold.allCases, id: \.self) { threshold in
                    Text(ScheduleStrings.minutes(threshold.rawValue)).tag(threshold)
                }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    private var rhythm: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(ScheduleStrings.rhythmTitle)
                    .chronoFont(.bodyEmphasis)
                    .foregroundStyle(theme.colors.textPrimary)
                Text(ScheduleStrings.rhythmDetail(dailyRest: model.capacity.dailyRest, locale: locale))
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            HStack(spacing: Spacing.sm) {
                ForEach(BreakRhythm.allCases, id: \.self) { option in
                    rhythmTile(option)
                }
            }
        }
    }

    private func rhythmTile(_ option: BreakRhythm) -> some View {
        let isSelected = option == model.draft.automation.rhythm
        return Button {
            model.draft.automation.rhythm = option
        } label: {
            ChoiceTile(
                title: ScheduleStrings.rhythm(option), value: ScheduleStrings.cycle(option, locale: locale),
                isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ScheduleStrings.rhythm(option))
        .accessibilityValue(ScheduleStrings.cycle(option, locale: locale))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var permission: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: ScheduleSymbol.warning)
                .foregroundStyle(theme.colors.statusWarning)
                .accessibilityHidden(true)
            Text(ScheduleStrings.notificationsOff)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textPrimary)
            Spacer(minLength: Spacing.md)
            Button(ScheduleStrings.openSettings) {
                if let url = URL(string: Self.notificationSettings) { openURL(url) }
            }
            .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
        }
    }
}

/// The lunch rule's two steppers (D9).
private struct LunchEditor: View {
    @Environment(\.locale) private var locale
    @Binding var rule: LunchRule
    let calendar: Calendar

    var body: some View {
        Form {
            stepper(
                ScheduleStrings.deduct(rule.deduction, locale: locale), value: $rule.deduction,
                in: ScheduleLimits.lunchDeduction,
                step: ScheduleLimits.lunchDeductionStep)
            stepper(
                ScheduleStrings.after(rule.threshold, locale: locale), value: $rule.threshold,
                in: ScheduleLimits.lunchThreshold,
                step: ScheduleLimits.lunchThresholdStep)
            Picker(ScheduleStrings.lunchStart, selection: $rule.start) {
                ForEach(
                    Array(stride(from: 0, to: ScheduleLimits.minutesPerDay, by: ScheduleLimits.timeStepMinutes)),
                    id: \.self
                ) { minutes in
                    Text(TimeOfDayFormat.text(TimeOfDay(minutes: minutes), calendar: calendar, locale: locale))
                        .tag(TimeOfDay(minutes: minutes))
                }
            }
            .accessibilityIdentifier(ScheduleAccessibilityID.lunchStart)
        }
        .padding(Spacing.xl)
    }

    private func stepper(
        _ title: String, value: Binding<Duration>, in range: ClosedRange<Duration>, step: Duration
    ) -> some View {
        let steps = Binding<Int>(
            get: { Int(value.wrappedValue / step) },
            set: { value.wrappedValue = step * $0 })
        return Stepper(title, value: steps, in: Int(range.lowerBound / step)...Int(range.upperBound / step))
    }
}
