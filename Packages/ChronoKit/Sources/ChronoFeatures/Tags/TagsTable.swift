import ChronoCore
import ChronoDesign
import SwiftUI

/// The tags as a table (spec tags "Table"). A double-click edits; the context menu matches the card's.
struct TagsTable: View {
    private enum Layout {
        /// Each row's content is pinned to this height, so the table's height below is exact (measured in the
        /// rendering test's PNG: macOS adds `rowPadding` around it).
        static let cellHeight: CGFloat = 36
        static let rowPadding: CGFloat = 8
        static let rowHeight = cellHeight + rowPadding
        static let headerHeight: CGFloat = 34
    }

    @Environment(\.locale) private var locale
    let model: TagsScreenViewModel
    @State private var selection: Tag.ID?

    var body: some View {
        Table(model.cards, selection: $selection) {
            TableColumn(TagsStrings.nameField) { card in
                HStack(spacing: Spacing.md) {
                    ColorDot(colorHex: card.tag.colorHex)
                    Text(verbatim: TagPill.label(card.tag.name))
                        .chronoFont(.body)
                }
                .opacity(card.tag.isArchived ? Opacity.disabled : 1)
                .frame(height: Layout.cellHeight)
            }
            TableColumn(TagsStrings.codeField) { monospaced($0.tag.shortCode ?? TagsStrings.none) }
            TableColumn(TagsStrings.weeklyTarget) { monospaced(targetText($0)) }
            TableColumn(TagsStrings.thisWeek) { monospaced(hours($0.weekLogged)) }
            TableColumn(TagsStrings.allTimeLogged) { monospaced(hours($0.allTime)) }
            TableColumn(TagsStrings.start) { TagStartButton(card: $0, model: model) }
        }
        .contextMenu(forSelectionType: Tag.ID.self) { ids in
            if let card = model.cards.first(where: { ids.contains($0.id) }) {
                TagMenuItems(card: card, model: model)
            }
        } primaryAction: { ids in
            if let id = ids.first { model.presentEdit(id) }
        }
        // The screen scrolls as a whole, so the table is as tall as its rows.
        .frame(height: Layout.headerHeight + Layout.rowHeight * CGFloat(model.cards.count))
        .accessibilityIdentifier(TagsAccessibilityID.table)
    }

    private func monospaced(_ text: String) -> some View {
        Text(text).chronoFont(.monoCaption)
    }

    private func hours(_ duration: Duration) -> String {
        duration.formatted(DurationFormat.compact.locale(locale))
    }

    private func targetText(_ card: TagCardModel) -> String {
        card.tag.weeklyTarget?.formatted(DurationFormat.targetHours.locale(locale)) ?? TagsStrings.none
    }
}
