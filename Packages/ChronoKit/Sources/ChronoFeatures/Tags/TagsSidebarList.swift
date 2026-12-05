import ChronoCore
import ChronoDesign
import SwiftUI

/// What a sidebar tag row can ask for; the composition root supplies each.
public struct TagsSidebarActions {
    let select: @MainActor (Tag.ID) -> Void
    let start: @MainActor (Tag.ID) -> Void
    let edit: @MainActor (Tag.ID) -> Void
    let archive: @MainActor (Tag.ID) -> Void

    public init(
        select: @escaping @MainActor (Tag.ID) -> Void, start: @escaping @MainActor (Tag.ID) -> Void,
        edit: @escaping @MainActor (Tag.ID) -> Void, archive: @escaping @MainActor (Tag.ID) -> Void
    ) {
        self.select = select
        self.start = start
        self.edit = edit
        self.archive = archive
    }
}

/// The tag rows under PROJECTS & TAGS (`ShellContent.projectsList`, spec tags D14).
public struct TagsSidebarList: View {
    @Environment(\.locale) private var locale
    @Environment(\.chronoTheme) private var theme
    private let model: TagsSidebarViewModel
    private let actions: TagsSidebarActions

    /// `actions.select` opens the tags screen on that tag.
    public init(model: TagsSidebarViewModel, actions: TagsSidebarActions) {
        self.model = model
        self.actions = actions
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            ForEach(model.rows) { row in
                TagsSidebarRowView(row: row, locale: locale) { actions.select(row.id) }
                    .contextMenu {
                        Button(TagsStrings.start) { actions.start(row.id) }
                        Button(TagsStrings.edit) { actions.edit(row.id) }
                        Button(TagsStrings.archive) { actions.archive(row.id) }
                    }
            }
            if model.hasFailed && model.rows.isEmpty {
                Text(TagsStrings.couldNotLoad)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textMuted)
                    .padding(.horizontal, Spacing.md)
            }
        }
        .task { await model.run() }
    }
}

/// One tag: colour dot, name and this week's hours, styled like the shell's route rows.
private struct TagsSidebarRowView: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    let row: TagsSidebarRow
    let locale: Locale
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                ColorDot(colorHex: row.colorHex)
                Text(row.name)
                    .chronoFont(.body)
                    .foregroundStyle(theme.colors.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: Spacing.xs)
                Text(row.hoursText(locale: locale))
                    .chronoFont(.monoCaption)
                    .foregroundStyle(theme.colors.textMuted)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background { if isHovered { shape.fill(theme.colors.surfaceHigh.opacity(Opacity.hover)) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) { isHovered = hovering }
        }
        .accessibilityLabel(row.accessibilityLabel(locale: locale))
        .accessibilityIdentifier(TagsAccessibilityID.sidebarTag(row.name))
    }
}

#Preview {
    @Previewable @State var model: TagsSidebarViewModel?
    let catalog = PreviewFixtures.TagCatalog()
    ThemePreviews {
        if let model {
            TagsSidebarList(
                model: model, actions: TagsSidebarActions(select: { _ in }, start: { _ in }, edit: { _ in }) { _ in })
        }
    }
    .frame(width: 560)
    .task {
        let stores = await PreviewFixtures.tagCatalogStores()
        model = TagsSidebarViewModel(
            stores: stores.stores, days: ManualDayChangeSource(), time: FixedTimeSource(catalog.now),
            calendar: .autoupdatingCurrent)
    }
}
