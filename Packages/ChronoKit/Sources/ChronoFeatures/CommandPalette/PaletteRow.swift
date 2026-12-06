import ChronoCore
import ChronoDesign
import SwiftUI

/// One result: a screen, a tag or an entry. The whole row is the button.
struct PaletteRow: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.calendar) private var calendar
    let item: PaletteItem
    let model: CommandPaletteViewModel
    let isHighlighted: Bool

    var body: some View {
        Button {
            model.choose(item)
        } label: {
            // The padding, the highlight and the hit area are the label's, so the whole row takes the click and not
            // just the drawn text.
            content
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: Radius.lg).fill(isHighlighted ? theme.colors.surfaceHigh : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder private var content: some View {
        switch item {
        case .destination(let route):
            HStack(spacing: Spacing.lg) {
                Image(systemName: route.symbol).frame(width: Layout.symbolWidth)
                Text(route.sidebarTitle).chronoFont(.bodyEmphasis)
                Spacer(minLength: Spacing.lg)
                if let keycap = route.keycap { Keycap(keycap) }
            }
        case .tag(let tag):
            HStack(spacing: Spacing.lg) {
                TagPill(name: tag.name, colorHex: tag.colorHex, size: .compact)
                if let summary = tag.summary ?? tag.kind {
                    Text(summary).chronoFont(.caption).foregroundStyle(theme.colors.textMuted).lineLimit(1)
                }
                Spacer(minLength: Spacing.lg)
                if tag.isArchived {
                    Text(PaletteViewStrings.archived).chronoFont(.caption).foregroundStyle(theme.colors.textMuted)
                }
            }
        case .entry(let entry):
            HStack(spacing: Spacing.lg) {
                Image(systemName: PaletteSymbol.entry).frame(width: Layout.symbolWidth)
                Text(title(of: entry)).chronoFont(.bodyEmphasis).lineLimit(1)
                ForEach(model.tags(of: entry)) { TagPill(name: $0.name, colorHex: $0.colorHex, size: .compact) }
                Spacer(minLength: Spacing.lg)
                Text(detail(of: entry)).chronoFont(.monoCaption).foregroundStyle(theme.colors.textMuted)
            }
        }
    }

    private func title(of entry: TimeEntry) -> String {
        entry.title.isEmpty ? TrackerViewStrings.untitled : entry.title
    }

    private func date(of entry: TimeEntry) -> String {
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale)
        style.timeZone = calendar.timeZone
        return entry.startedAt.formatted(style)
    }

    private func detail(of entry: TimeEntry) -> String {
        "\(entry.activeDuration.formatted(DurationFormat.compact.locale(locale))) · \(date(of: entry))"
    }

    private var label: String {
        switch item {
        case .destination(let route): PaletteViewStrings.screenLabel(route.sidebarTitle)
        case .tag(let tag):
            tag.isArchived ? PaletteViewStrings.archivedTagLabel(tag.name) : PaletteViewStrings.tagLabel(tag.name)
        case .entry(let entry):
            PaletteViewStrings.entryLabel(
                title(of: entry), duration: entry.activeDuration.formatted(DurationFormat.compact.locale(locale)),
                date: date(of: entry))
        }
    }

    private var identifier: String {
        switch item {
        case .destination: PaletteAccessibilityID.rowDestination
        case .tag: PaletteAccessibilityID.rowTag
        case .entry: PaletteAccessibilityID.rowEntry
        }
    }

    private enum Layout {
        static let symbolWidth: CGFloat = 20
    }
}
