import ChronoCore
import ChronoDesign
import SwiftUI

/// The command palette (spec command-palette): a search field over the results in three sections.
public struct CommandPaletteSheet: View {
    private enum Layout {
        static let width: CGFloat = 520
        static let listHeight: CGFloat = 440
    }

    @Environment(\.chronoTheme) private var theme
    @Bindable var model: CommandPaletteViewModel

    public init(model: CommandPaletteViewModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            ChronoSearchField(PaletteViewStrings.search, text: $model.query, prompt: PaletteViewStrings.prompt)
                .onSubmit { model.chooseHighlighted() }
                .accessibilityIdentifier(PaletteAccessibilityID.field)
            if let failure = model.failure {
                Text(failure)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.statusDanger)
                    .accessibilityIdentifier(PaletteAccessibilityID.failure)
            }
            results
        }
        .padding(Spacing.xl)
        .frame(width: Layout.width, height: Layout.listHeight)
        .foregroundStyle(theme.colors.textPrimary)
        .background(theme.colors.surfaceContainer)
        .background(
            PaletteKeyMonitor(up: { model.move(by: -1) }, down: { model.move(by: 1) }, escape: { model.cancel() })
        )
        .task { await model.load() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(PaletteViewStrings.search)
        .accessibilityIdentifier(PaletteAccessibilityID.sheet)
    }

    @ViewBuilder private var results: some View {
        if model.sections.isEmpty {
            Text(PaletteViewStrings.noMatches(model.query))
                .chronoFont(.body)
                .foregroundStyle(theme.colors.textMuted)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier(PaletteAccessibilityID.empty)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Spacing.xs) {
                        ForEach(model.sections) { section in
                            VStack(alignment: .leading, spacing: Spacing.xs) {
                                Text(title(of: section.kind))
                                    .chronoFont(.label)
                                    .foregroundStyle(theme.colors.textMuted)
                                    .padding(.horizontal, Spacing.lg)
                                    .padding(.top, Spacing.md)
                                    .accessibilityAddTraits(.isHeader)
                                ForEach(section.items) { item in
                                    PaletteRow(item: item, model: model, isHighlighted: item.id == model.highlighted)
                                        .id(item.id)
                                }
                            }
                            // Named, so the section is a labelled group and not an unnamed wrapper.
                            .accessibilityElement(children: .contain)
                            .accessibilityLabel(title(of: section.kind))
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .onChange(of: model.highlighted) { _, id in
                    if let id { proxy.scrollTo(id) }
                }
            }
        }
    }

    private func title(of kind: PaletteSectionKind) -> String {
        switch kind {
        case .destinations: PaletteViewStrings.goTo
        case .tags: TrackerViewStrings.tags
        case .entries: PaletteViewStrings.entries
        }
    }
}
