import ChronoCore
import ChronoDesign
import SwiftUI

/// Which tags the hero and the picker offer (spec tracker D6). Pure, so it tests without a view.
enum TagChoices {
    /// The chosen tags first, then other unarchived ones in sidebar order, up to `TrackerLimits.maximumTagChips`
    /// (more only when more are chosen).
    static func chips(tags: [Tag], chosen: [Tag.ID]) -> [Tag] {
        let picked = chosen.compactMap { id in tags.first { $0.id == id } }
        let others = tags.filter { !$0.isArchived && !chosen.contains($0.id) }
        return picked + others.prefix(max(0, TrackerLimits.maximumTagChips - picked.count))
    }

    /// The picker's list: unarchived tags whose name contains `query`.
    static func matches(tags: [Tag], query: String) -> [Tag] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        return tags.filter {
            !$0.isArchived && (needle.isEmpty || $0.name.localizedCaseInsensitiveContains(needle))
        }
    }
}

/// The tags of the session or draft, and "+ Tag" (also ⌥T).
struct TagChips: View {
    @Environment(\.chronoTheme) private var theme
    @Bindable var model: TrackerViewModel

    private var controls: TimerControlsViewModel { model.controls }

    var body: some View {
        HStack(spacing: Spacing.md) {
            Text(TrackerViewStrings.tags)
                .chronoFont(.label)
                .foregroundStyle(theme.colors.textMuted)
            ForEach(TagChoices.chips(tags: controls.tags, chosen: controls.chosenTagIDs)) { tag in
                TagToggleChip(tag: tag, isChosen: controls.chosenTagIDs.contains(tag.id)) {
                    Task { await controls.toggleTag(tag.id) }
                }
            }
            Button {
                model.isPickingTags = true
            } label: {
                Label(TrackerViewStrings.addTag, systemImage: TrackerSymbol.add)
                    .chronoFont(.caption)
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.colors.textSecondary)
            .accessibilityLabel(TrackerViewStrings.addTagLabel)
            .accessibilityIdentifier(TrackerAccessibilityID.addTag)
            .popover(isPresented: $model.isPickingTags) { TagPicker(controls: controls) }
        }
    }
}

/// A tag that a click adds or removes; a check mark, not only the colour, says it is chosen.
struct TagToggleChip: View {
    let tag: Tag
    let isChosen: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: Spacing.xs) {
                TagPill(name: tag.name, colorHex: tag.colorHex)
                if isChosen {
                    Image(systemName: TrackerSymbol.check)
                        .chronoFont(.micro)
                        .accessibilityHidden(true)
                }
            }
            .opacity(isChosen ? 1 : Opacity.disabled)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tag.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier(TrackerAccessibilityID.tagChip(tag.name))
    }
}

/// A search field over every unarchived tag; Return toggles the first match, Esc closes (D6).
struct TagPicker: View {
    private enum Layout {
        static let width: CGFloat = 260
        static let listHeight: CGFloat = 220
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    let controls: TimerControlsViewModel
    @State private var query = ""
    @FocusState private var isSearching: Bool

    private var matches: [Tag] { TagChoices.matches(tags: controls.tags, query: query) }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            ChronoSearchField(TrackerViewStrings.searchTags, text: $query, prompt: TrackerViewStrings.searchTags)
                .focused($isSearching)
                .onSubmit {
                    guard let first = matches.first else { return }
                    Task { await controls.toggleTag(first.id) }
                    dismiss()
                }
                .accessibilityIdentifier(TrackerAccessibilityID.tagSearch)
            if matches.isEmpty {
                Text(TrackerViewStrings.noTags)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.xxs) {
                    ForEach(matches) { tag in row(tag) }
                }
            }
            .frame(height: Layout.listHeight)
        }
        .padding(Spacing.lg)
        .frame(width: Layout.width)
        .onAppear { isSearching = true }
        .onExitCommand { dismiss() }
    }

    private func row(_ tag: Tag) -> some View {
        let isChosen = controls.chosenTagIDs.contains(tag.id)
        return Button {
            Task { await controls.toggleTag(tag.id) }
        } label: {
            HStack(spacing: Spacing.md) {
                ColorDot(colorHex: tag.colorHex)
                Text(verbatim: TagPill.label(tag.name)).chronoFont(.body)
                Spacer(minLength: Spacing.md)
                if isChosen {
                    Image(systemName: TrackerSymbol.check).accessibilityHidden(true)
                }
            }
            .padding(.vertical, Spacing.xs)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tag.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
