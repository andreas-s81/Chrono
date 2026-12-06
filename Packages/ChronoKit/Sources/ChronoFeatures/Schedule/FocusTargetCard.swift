import ChronoDesign
import SwiftUI

/// "Focus Target" in the sidebar footer (spec schedule D22). It redraws by itself only while a session runs.
public struct FocusTargetCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    private let model: FocusTargetViewModel

    public init(model: FocusTargetViewModel) {
        self.model = model
    }

    public var body: some View {
        // A container, not a `Group`: the task must survive the switch between the two branches.
        VStack(spacing: 0) {
            if model.isRunning {
                TimelineView(.everyMinute) { _ in card }
            } else {
                card
            }
        }
        .task { await model.run() }
    }

    private var card: some View {
        let value = model.value(locale: locale)
        let overtime = model.overtimeText(locale: locale)
        return HStack(spacing: Spacing.lg) {
            Image(systemName: ScheduleSymbol.focus)
                .foregroundStyle(theme.colors.accentPrimary)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(ScheduleStrings.focusTarget)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                Text(value)
                    .chronoFont(.monoCaption)
                    .foregroundStyle(theme.colors.textPrimary)
                if let overtime = model.overtimeText(locale: locale) {
                    Text(overtime)
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.textSecondary)
                }
            }
            Spacer(minLength: Spacing.md)
            Circle()
                .fill(model.isRunning ? theme.colors.accentPrimary : theme.colors.textMuted)
                .frame(width: Layout.dot, height: Layout.dot)
        }
        .padding(Spacing.lg)
        .background(theme.colors.surfaceContainer, in: RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(ScheduleStrings.focusTarget)
        .accessibilityValue(
            [value, overtime, model.isRunning ? SharedStrings.recording : ScheduleStrings.notRecording]
                .compactMap { $0 }.joined(separator: ", ")
        )
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier(ScheduleAccessibilityID.footer)
    }

    private enum Layout {
        static let dot: CGFloat = 8
    }
}
