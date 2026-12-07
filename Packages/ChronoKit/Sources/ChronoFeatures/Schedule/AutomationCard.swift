import ChronoCore
import ChronoDesign
import SwiftUI

/// "Automatic Breaks & Ergonomics" (spec schedule D6–D10, D14).
struct AutomationCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable var model: ScheduleScreenViewModel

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
                .disabled(!model.settings.automation.isEnabled)
                if model.showsPermissionRow { NotificationsOffRow() }
            }
        }
        .sheet(item: $model.lunchEditor) { editor in
            LunchDialog(editor: editor)
        }
    }

    private var header: some View {
        CardHeader(
            symbol: ScheduleSymbol.automation, title: ScheduleStrings.automationTitle,
            subtitle: ScheduleStrings.automationSubtitle
        ) {
            Toggle(ScheduleStrings.automationTitle, isOn: model.binding(\.automation.isEnabled))
                .labelsHidden()
                .toggleStyle(.switch)
                .accessibilityIdentifier(ScheduleAccessibilityID.automation)
        }
    }

    private var lunch: some View {
        let lunch = model.settings.automation.lunch
        return SettingRow(
            title: ScheduleStrings.lunchTitle,
            detail: ScheduleStrings.lunchSummary(lunch, isOn: lunch.isEnabled, locale: locale)
        ) {
            Button(ScheduleStrings.configure) { model.configureLunch() }
                .buttonStyle(ChronoButtonStyle(.secondary))
                .accessibilityIdentifier(ScheduleAccessibilityID.lunchConfigure)
        }
    }

    private var idle: some View {
        SettingRow(title: ScheduleStrings.idleTitle, detail: ScheduleStrings.idleSubtitle) {
            Picker(ScheduleStrings.idleTitle, selection: model.binding(\.automation.idleThreshold)) {
                ForEach(IdleThreshold.allCases, id: \.self) { threshold in
                    Text(ScheduleStrings.minutes(threshold.rawValue)).tag(threshold)
                }
            }
            .labelsHidden()
            .fixedSize()
            .accessibilityIdentifier(ScheduleAccessibilityID.idleThreshold)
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
        let isSelected = option == model.settings.automation.rhythm
        return Button {
            Task { await model.apply { $0.automation.rhythm = option } }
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
}
