import ChronoCore
import ChronoDesign
import SwiftUI

/// Identifiers for UI tests (NFR MN4).
public enum AutomationAccessibilityID {
    public static let card = "automation.nudges"
    public static let morning = "automation.nudges.morning"
    public static let evening = "automation.nudges.evening"
}

/// "Nudges & Shortcuts" on Schedule & Workweek (spec automation D13). It applies at once, apart from the screen's
/// Save.
public struct NudgesCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    private let model: NudgesCardViewModel

    public init(model: NudgesCardViewModel) {
        self.model = model
    }

    public var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Text(NudgeStrings.cardTitle)
                        .chronoFont(.bodyEmphasis)
                        .accessibilityAddTraits(.isHeader)
                    Text(NudgeStrings.cardSubtitle)
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                row(
                    NudgeStrings.morningSwitch, detail: NudgeStrings.morningDetail,
                    isOn: Binding(get: { model.settings.morning }, set: { on in Task { await model.setMorning(on) } }),
                    identifier: AutomationAccessibilityID.morning)
                CardDivider()
                row(
                    NudgeStrings.eveningSwitch,
                    detail: NudgeStrings.eveningDetail(
                        EveningNudge.grace.formatted(DurationFormat.compact.locale(locale))),
                    isOn: Binding(get: { model.settings.evening }, set: { on in Task { await model.setEvening(on) } }),
                    identifier: AutomationAccessibilityID.evening)
                Text(NudgeStrings.shortcutsNote)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if model.showsPermissionRow { permission }
                if let failure = model.failure {
                    Text(failure)
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.statusDanger)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AutomationAccessibilityID.card)
        .task { await model.run() }
    }

    private func row(_ title: String, detail: String, isOn: Binding<Bool>, identifier: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(title)
                    .chronoFont(.bodyEmphasis)
                Text(detail)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Spacing.md)
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .accessibilityIdentifier(identifier)
        }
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
                if let url = URL(string: AutomationCard.notificationSettings) { openURL(url) }
            }
            .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
        }
    }
}
