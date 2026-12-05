import ChronoCore
import ChronoDesign
import SwiftUI

/// The cards in adaptive columns, with drag to reorder and `⌥⌘↑`/`⌥⌘↓` on the focused card (spec tags D9).
struct TagsGrid: View {
    private enum Layout {
        static let minimumCardWidth: CGFloat = 280
    }

    let model: TagsScreenViewModel
    @FocusState private var focused: Tag.ID?

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: Layout.minimumCardWidth), spacing: Spacing.xl, alignment: .top)],
            alignment: .leading, spacing: Spacing.xl
        ) {
            ForEach(model.cards) { card in
                cell(card)
            }
            TagGhostCard { model.presentCreate() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(TagsStrings.gridLabel)
        .onChange(of: model.focusedTagID, initial: true) { _, id in focused = id }
    }

    private func cell(_ card: TagCardModel) -> some View {
        TagCard(card: card, model: model)
            .id(card.id)
            .contextMenu { TagMenuItems(card: card, model: model) }
            .focusable()
            .focused($focused, equals: card.id)
            .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                guard press.modifiers.contains([.command, .option]) else { return .ignored }
                let offset = press.key == .upArrow ? -1 : 1
                Task { await model.move(card.id, by: offset) }
                return .handled
            }
            .draggable(card.id.uuidString)
            .dropDestination(for: String.self) { items, _ in
                guard let dragged = items.first.flatMap(Tag.ID.init(uuidString:)) else { return }
                Task { await model.move(dragged, onto: card.id) }
            }
    }
}

/// The actions of a tag, shared by the card's `⋯` menu, its context menu and the table's.
struct TagMenuItems: View {
    let card: TagCardModel
    let model: TagsScreenViewModel

    var body: some View {
        Button(TagsStrings.edit) { model.presentEdit(card.id) }
        if !card.tag.isArchived {
            Button(TagsStrings.moveUp) { Task { await model.move(card.id, by: -1) } }
                .disabled(!model.canMove(card.id, by: -1))
            Button(TagsStrings.moveDown) { Task { await model.move(card.id, by: 1) } }
                .disabled(!model.canMove(card.id, by: 1))
        }
        Button(card.tag.isArchived ? TagsStrings.unarchive : TagsStrings.archive) {
            Task { await model.setArchived(!card.tag.isArchived, id: card.id) }
        }
        Divider()
        Button(TagsStrings.delete, role: .destructive) { model.requestDelete(card.id) }
    }
}

/// Start, "Recording" while the tag's session runs (spec tags D8), or Unarchive for an archived tag.
struct TagStartButton: View {
    let card: TagCardModel
    let model: TagsScreenViewModel

    var body: some View {
        // The label never wraps, however narrow the card.
        button.fixedSize()
    }

    @ViewBuilder private var button: some View {
        if card.tag.isArchived {
            Button(TagsStrings.unarchive) { Task { await model.setArchived(false, id: card.id) } }
                .buttonStyle(ChronoButtonStyle(.secondary))
        } else {
            let isRecording = model.recordingTagID == card.id
            Button(isRecording ? TagsStrings.recording : TagsStrings.start) {
                Task { await model.start(card.id) }
            }
            .buttonStyle(ChronoButtonStyle(.secondary))
            .disabled(isRecording)
            .accessibilityLabel(
                isRecording ? TagsStrings.recordingTag(card.tag.name) : TagsStrings.startTag(card.tag.name)
            )
            .accessibilityIdentifier(TagsAccessibilityID.start(card.tag.name))
        }
    }
}
