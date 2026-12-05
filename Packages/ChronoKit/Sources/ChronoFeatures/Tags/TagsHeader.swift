import ChronoCore
import ChronoDesign
import SwiftUI

/// Overline, title and subtitle, then the filter, "Show Archived", the grid/table switch and Create Tag.
struct TagsHeader: View {
    private enum Layout {
        static let searchWidth: CGFloat = 240
    }

    @Environment(\.chronoTheme) private var theme
    let title: String
    @Bindable var model: TagsScreenViewModel
    let createKeycap: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            titles
            controls
        }
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.sm) {
                Text(TagsStrings.overline)
                    .chronoFont(.label)
                    .foregroundStyle(theme.colors.textMuted)
                Text(TagsStrings.activeBuckets(model.activeCount))
                    .chronoFont(.monoCaption)
                    .foregroundStyle(theme.colors.accentPrimary)
            }
            Text(title)
                .chronoFont(.sectionHeader)
                .foregroundStyle(theme.colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(TagsStrings.subtitle)
                .chronoFont(.body)
                .foregroundStyle(theme.colors.textSecondary)
        }
    }

    private var controls: some View {
        HStack(spacing: Spacing.lg) {
            ChronoSearchField(TagsStrings.filterLabel, text: $model.query, prompt: TagsStrings.filterPrompt)
                .frame(width: Layout.searchWidth)
                .accessibilityIdentifier(TagsAccessibilityID.filter)
            Toggle(TagsStrings.showArchived, isOn: $model.showsArchived)
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityIdentifier(TagsAccessibilityID.showArchived)
            Spacer(minLength: 0)
            ChronoSegmentedControl(
                TagsStrings.viewModeLabel, selection: $model.viewMode, options: TagsViewMode.allCases,
                title: TagsStrings.viewMode
            )
            .accessibilityIdentifier(TagsAccessibilityID.viewMode)
            createButton
        }
    }

    private var createButton: some View {
        Button {
            model.presentCreate()
        } label: {
            HStack(spacing: Spacing.sm) {
                Text(TagsStrings.createTag)
                if let createKeycap { Keycap(createKeycap) }
            }
        }
        .buttonStyle(ChronoButtonStyle(.primary, shape: .pill))
        .accessibilityIdentifier(TagsAccessibilityID.create)
    }
}
