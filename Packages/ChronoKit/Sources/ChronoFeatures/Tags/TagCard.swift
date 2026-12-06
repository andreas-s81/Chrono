import ChronoCore
import ChronoDesign
import SwiftUI

/// One tag in the grid (spec tags "Grid"): name and code, description, weekly progress, all-time time and type.
struct TagCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let card: TagCardModel
    let model: TagsScreenViewModel

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                TagCardTitle(card: card, model: model)
                if let summary = card.tag.summary {
                    Text(summary)
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.textSecondary)
                        .lineLimit(1)
                }
                TagCardProgress(card: card, locale: locale)
                TagCardFooter(card: card, model: model, locale: locale)
            }
        }
        .opacity(card.tag.isArchived ? Opacity.hover : 1)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(TagsAccessibilityID.card(card.tag.name))
    }
}

/// Dot, `#name`, the short-code chip and the `⋯` menu.
private struct TagCardTitle: View {
    @Environment(\.chronoTheme) private var theme
    let card: TagCardModel
    let model: TagsScreenViewModel
    private var tag: Tag { card.tag }

    var body: some View {
        HStack(spacing: Spacing.md) {
            ColorDot(colorHex: tag.colorHex)
            Text(verbatim: TagPill.label(tag.name))
                .chronoFont(.bodyEmphasis)
                .foregroundStyle(theme.colors.textPrimary)
                .lineLimit(1)
            if let code = tag.shortCode {
                Text(verbatim: code)
                    .chronoFont(.micro)
                    .foregroundStyle(theme.colors.textMuted)
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, Spacing.xxs)
                    .background(Capsule().fill(theme.colors.surfaceHigh))
            }
            Spacer(minLength: 0)
            menu
        }
    }

    private var menu: some View {
        Menu(TagsStrings.tagActions(tag.name), systemImage: TagsSymbol.more) {
            TagMenuItems(card: card, model: model)
        }
        .labelStyle(.iconOnly)
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityIdentifier(TagsAccessibilityID.menu(tag.name))
    }
}

/// "Weekly Progress  14h 20m / 18h" and the bar, or "No target".
private struct TagCardProgress: View {
    @Environment(\.chronoTheme) private var theme
    let card: TagCardModel
    let locale: Locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack {
                Text(TagsStrings.weeklyProgress)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textMuted)
                Spacer()
                Text(valueText)
                    .chronoFont(.monoCaption)
                    .foregroundStyle(
                        card.progress?.isOver == true ? theme.colors.statusWarning : theme.colors.textSecondary)
            }
            if let progress = card.progress {
                ChronoProgressBar(fraction: progress.fraction, label: TagsStrings.weeklyProgress)
            }
        }
    }

    private var valueText: String {
        let logged = card.weekLogged.formatted(DurationFormat.compact.locale(locale))
        guard let progress = card.progress else { return TagsStrings.noTarget }
        let target = progress.target.formatted(DurationFormat.compact.locale(locale))
        return TagsStrings.progress(logged, target, progress.percentText(locale: locale))
    }
}

/// ALL-TIME, TYPE and Start.
private struct TagCardFooter: View {
    @Environment(\.chronoTheme) private var theme
    let card: TagCardModel
    let model: TagsScreenViewModel
    let locale: Locale

    var body: some View {
        HStack(alignment: .bottom, spacing: Spacing.xxxl) {
            labelled(TagsStrings.allTime, card.allTime.formatted(DurationFormat.compact.locale(locale)))
            if let kind = card.tag.kind {
                labelled(TagsStrings.type, kind)
            }
            Spacer(minLength: 0)
            TagStartButton(card: card, model: model)
        }
    }

    private func labelled(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(label)
                .chronoFont(.label)
                .foregroundStyle(theme.colors.textSecondary)
            Text(value)
                .chronoFont(.monoCaption)
                .foregroundStyle(theme.colors.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The last grid cell: a dashed "New Project Bucket" card that opens the create sheet.
struct TagGhostCard: View {
    private enum Layout {
        static let dash: [CGFloat] = [6, 4]
        static let lineWidth: CGFloat = 1
        static let minHeight: CGFloat = 160
    }

    @Environment(\.chronoTheme) private var theme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: Spacing.sm) {
                Image(systemName: TagsSymbol.plus)
                    .chronoFont(.sectionHeader)
                Text(TagsStrings.newBucket)
                    .chronoFont(.caption)
            }
            .foregroundStyle(theme.colors.textMuted)
            .frame(maxWidth: .infinity, minHeight: Layout.minHeight)
            .contentShape(Rectangle())
            .overlay(
                RoundedRectangle(cornerRadius: Radius.xl, style: .continuous)
                    .strokeBorder(
                        theme.colors.borderSubtle,
                        style: StrokeStyle(lineWidth: Layout.lineWidth, dash: Layout.dash)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(TagsStrings.newBucket)
        .accessibilityIdentifier(TagsAccessibilityID.ghostCard)
    }
}
