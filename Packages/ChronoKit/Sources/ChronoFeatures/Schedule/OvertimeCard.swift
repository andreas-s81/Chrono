import ChronoCore
import ChronoDesign
import SwiftUI

/// "Overtime" (spec schedule D25): the balance so far, and the overtime from before Chrono that starts it, stored on
/// Return or when the field loses focus (D1).
struct OvertimeCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable var model: ScheduleScreenViewModel

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                CardHeader(
                    symbol: ScheduleSymbol.overtime, title: ScheduleStrings.overtimeTitle,
                    subtitle: ScheduleStrings.overtimeSubtitle)
                SettingRow(title: ScheduleStrings.overtimeSeedLabel, detail: ScheduleStrings.overtimeSeedDetail) {
                    ChronoTextField(
                        ScheduleStrings.overtimeSeedLabel, text: $model.overtimeSeedText, prompt: Self.placeholder,
                        focusChanged: model.fieldFocus(.overtimeSeed)
                    )
                    .onSubmit { Task { await model.commit(.overtimeSeed) } }
                    .frame(width: Layout.fieldWidth)
                    .accessibilityIdentifier(ScheduleAccessibilityID.overtimeSeed)
                }
                if model.overtimeSeedIsInvalid {
                    Text(ScheduleStrings.overtimeSeedInvalid)
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.statusDanger)
                }
                CardDivider()
                HStack {
                    Text(ScheduleStrings.overtimeTotalLabel)
                        .chronoFont(.bodyEmphasis)
                        .foregroundStyle(theme.colors.textPrimary)
                    Spacer(minLength: Spacing.md)
                    Text(ScheduleStrings.signed(model.overtimeTotal, locale: locale))
                        .chronoFont(.monoCaption)
                        .foregroundStyle(theme.colors.textPrimary)
                        .accessibilityIdentifier(ScheduleAccessibilityID.overtimeTotal)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private static let placeholder = "0:00"

    private enum Layout {
        static let fieldWidth: CGFloat = 110
    }
}
