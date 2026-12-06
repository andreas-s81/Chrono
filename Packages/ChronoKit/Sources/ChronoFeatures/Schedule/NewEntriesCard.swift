import ChronoCore
import ChronoDesign
import SwiftUI

/// "New Entries" (spec schedule D24): the title a new entry or timer gets when none was typed.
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
                    ScheduleStrings.defaultTitleLabel, text: title, prompt: ScheduleStrings.builtInDefaultTitle
                )
                .accessibilityIdentifier(ScheduleAccessibilityID.defaultTitle)
                Text(ScheduleStrings.defaultTitleDetail)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
        }
    }

    /// Typing stops at the longest title an entry can have.
    private var title: Binding<String> {
        Binding(
            get: { model.draft.defaultTitle },
            set: { model.draft.defaultTitle = String($0.prefix(TimeEntry.maximumTitleLength)) })
    }
}
