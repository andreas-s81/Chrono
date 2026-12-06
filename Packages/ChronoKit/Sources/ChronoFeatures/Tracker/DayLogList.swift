import ChronoCore
import ChronoDesign
import SwiftUI

/// "Today's Timeline": filter chips, the export shortcut and the day blocks (spec tracker D10–D13, D16).
struct DayLogList: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TrackerViewModel
    let openExport: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            header
            if model.rows.isEmpty {
                EmptyState(
                    symbol: ShellRoute.tracker.symbol, title: TrackerViewStrings.emptyTitle,
                    message: TrackerViewStrings.emptyMessage)
            }
            ForEach(model.sections) { section in
                block(section)
            }
        }
    }

    private var header: some View {
        HStack(spacing: Spacing.lg) {
            SectionHeader(title: TrackerViewStrings.timeline, count: model.rows.count)
            filterChip(TrackerViewStrings.all, tag: nil, identifier: TrackerAccessibilityID.filterAll)
            ForEach(model.filterTags) { tag in
                filterChip(TagPill.label(tag.name), tag: tag.id, identifier: TrackerAccessibilityID.filter(tag.name))
            }
            Button(TrackerViewStrings.openExport, systemImage: TrackerSymbol.export, action: openExport)
                .buttonStyle(.chronoIcon(size: .compact))
                .accessibilityIdentifier(TrackerAccessibilityID.export)
        }
    }

    private func filterChip(_ title: String, tag: Tag.ID?, identifier: String) -> some View {
        let isChosen = model.filter == tag
        return Button {
            model.filter = tag
        } label: {
            Text(title)
                .chronoFont(.caption)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.xs)
                .background(isChosen ? theme.colors.surfaceHigh : .clear, in: Capsule())
                .foregroundStyle(isChosen ? theme.colors.textPrimary : theme.colors.textSecondary)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }

    private func block(_ section: LogSection) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            // The running row's time moves the subtotal, so redraw by the minute while it runs.
            TimelineView(.everyMinute(while: model.controls.isRunning)) { _ in
                HStack(spacing: Spacing.md) {
                    Label(title(of: section.block), systemImage: symbol(of: section.block))
                        .chronoFont(.label)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: Spacing.md)
                    Text(
                        TrackerViewStrings.subtotal(
                            section.subtotal(at: model.now).formatted(
                                DurationFormat.hoursAndMinutes.locale(locale)))
                    )
                    .chronoFont(.monoCaption)
                }
                .foregroundStyle(theme.colors.textMuted)
            }
            ChronoCard {
                VStack(spacing: Spacing.lg) {
                    ForEach(section.rows) { row in
                        EntryRow(model: model, row: row)
                    }
                }
            }
        }
    }

    private func title(of block: DayBlock) -> String {
        switch block {
        case .morning: TrackerViewStrings.morning
        case .afternoon: TrackerViewStrings.afternoon
        case .evening: TrackerViewStrings.evening
        }
    }

    private func symbol(of block: DayBlock) -> String {
        switch block {
        case .morning: TrackerSymbol.morning
        case .afternoon: TrackerSymbol.afternoon
        case .evening: TrackerSymbol.evening
        }
    }
}
