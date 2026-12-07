import ChronoCore
import ChronoDesign
import SwiftUI

/// "New Entries" (spec schedule D24): the title a new entry or timer gets when none was typed. Stored on Return or
/// when the field loses focus (D1).
struct NewEntriesCard: View {
    @Environment(\.chronoTheme) private var theme
    @Bindable var model: ScheduleScreenViewModel

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                CardHeader(
                    symbol: ScheduleSymbol.newEntries, title: ScheduleStrings.newEntriesTitle,
                    subtitle: ScheduleStrings.newEntriesSubtitle)
                ChronoTextField(
                    ScheduleStrings.defaultTitleLabel, text: $model.defaultTitleText,
                    prompt: ScheduleStrings.builtInDefaultTitle, focusChanged: model.fieldFocus(.defaultTitle)
                )
                .onSubmit { Task { await model.commit(.defaultTitle) } }
                .accessibilityIdentifier(ScheduleAccessibilityID.defaultTitle)
                Text(ScheduleStrings.defaultTitleDetail)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
        }
    }
}
