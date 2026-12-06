import ChronoCore
import ChronoDesign
import SwiftUI

/// "Automatic Local Backups": how often, where, and how much history to keep (spec data-portability D3, D4).
struct BackupCard: View {
    @Environment(\.chronoTheme) private var theme
    @Bindable var model: PortabilityViewModel
    let reveal: () -> Void

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                ScheduleCardHeader(
                    symbol: PortabilitySymbol.backups, title: PortabilityViewStrings.backupsTitle,
                    subtitle: PortabilityViewStrings.backupsSubtitle)
                frequency
                location
                ScheduleDivider()
                retention
            }
        }
    }

    private var frequency: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(PortabilityViewStrings.frequencyTitle)
                .chronoFont(.bodyEmphasis)
            ChronoSegmentedControl(
                PortabilityViewStrings.frequencyTitle,
                selection: Binding(
                    get: { model.policy.frequency }, set: { new in Task { await model.choose(frequency: new) } }),
                options: BackupFrequency.allCases, title: Self.title
            )
            .accessibilityIdentifier(PortabilityAccessibilityID.frequency)
        }
    }

    private var location: some View {
        ScheduleRow(title: PortabilityViewStrings.locationTitle, detail: PortabilityViewStrings.locationDetail) {
            Button(PortabilityViewStrings.reveal, systemImage: PortabilitySymbol.reveal, action: reveal)
                .buttonStyle(ChronoButtonStyle(.secondary))
                .accessibilityIdentifier(PortabilityAccessibilityID.reveal)
        }
    }

    private var retention: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            ScheduleRow(title: PortabilityViewStrings.retentionTitle, detail: PortabilityViewStrings.retentionDetail) {
                Picker(
                    PortabilityViewStrings.retentionTitle,
                    selection: Binding(
                        get: { model.policy.keepLast }, set: { new in Task { await model.choose(keepLast: new) } })
                ) {
                    ForEach(BackupPolicy.keepChoices, id: \.self) { count in
                        Text(PortabilityViewStrings.keepLast(count)).tag(Int?.some(count))
                    }
                    Text(PortabilityViewStrings.keepAll).tag(Int?.none)
                }
                .labelsHidden()
                .fixedSize()
                .accessibilityIdentifier(PortabilityAccessibilityID.keep)
            }
            Toggle(
                PortabilityViewStrings.pruneOlder(Int(BackupPolicy.maximumAge.wholeSeconds / Self.secondsPerDay)),
                isOn: Binding(
                    get: { model.policy.pruneOlderThanDays },
                    set: { new in Task { await model.choose(pruneOlderThanDays: new) } })
            )
            .toggleStyle(.switch)
            .chronoFont(.body)
            .accessibilityIdentifier(PortabilityAccessibilityID.prune)
        }
    }

    private static let secondsPerDay: Int64 = Duration.hours(24).wholeSeconds

    private static func title(_ frequency: BackupFrequency) -> String {
        switch frequency {
        case .hourly: PortabilityViewStrings.hourly
        case .daily: PortabilityViewStrings.daily
        case .weekly: PortabilityViewStrings.weekly
        case .onQuit: PortabilityViewStrings.onQuit
        }
    }
}
