import ChronoDesign
import SwiftUI

/// The sheet layout of the Settings dialogs (spec schedule "Dialogs"): title, subtitle and ✕; the rows; a footer with
/// a note (the preview, or why Apply is off), Cancel and Apply. Esc cancels, Return applies.
struct SettingsDialog<Content: View>: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    let title: String
    let subtitle: String
    let note: String
    let isNoteAWarning: Bool
    let canApply: Bool
    let apply: () async -> Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            header
            content
            CardDivider()
            footer
        }
        .padding(Spacing.xxxl)
        .frame(width: SettingsDialogLayout.width)
        .foregroundStyle(theme.colors.textPrimary)
        .background(theme.colors.surfaceContainer)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(title)
                    .chronoFont(.sectionHeader)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .chronoFont(.body)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            Spacer(minLength: Spacing.md)
            Button {
                dismiss()
            } label: {
                Image(systemName: ScheduleSymbol.close)
            }
            .buttonStyle(ChronoIconButtonStyle())
            .accessibilityLabel(ScheduleStrings.close)
        }
    }

    private var footer: some View {
        HStack(spacing: Spacing.lg) {
            Text(note)
                .chronoFont(.caption)
                .foregroundStyle(isNoteAWarning ? theme.colors.statusDanger : theme.colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(ScheduleAccessibilityID.dialogNote)
            Spacer(minLength: Spacing.md)
            Button(ScheduleStrings.cancel) { dismiss() }
                .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier(ScheduleAccessibilityID.dialogCancel)
            Button(ScheduleStrings.apply) { Task { if await apply() { dismiss() } } }
                .buttonStyle(ChronoButtonStyle(.primary, shape: .rounded))
                .keyboardShortcut(.defaultAction)
                .disabled(!canApply)
                .accessibilityIdentifier(ScheduleAccessibilityID.dialogApply)
        }
    }
}

/// The dialog's measures. Outside the view, because a generic type can't hold static values.
private enum SettingsDialogLayout {
    static let width: CGFloat = 560
}
