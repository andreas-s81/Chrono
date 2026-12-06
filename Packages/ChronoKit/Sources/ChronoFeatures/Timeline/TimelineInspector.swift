import ChronoCore
import ChronoDesign
import SwiftUI

/// The selected entry, read-only, with Edit, Duplicate and Delete; the running session offers Edit and Discard
/// (spec timeline D10, D13).
struct TimelineInspector: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel

    private var format: TimelineFormat { TimelineFormat(locale: locale, calendar: model.calendar) }

    var body: some View {
        if let row = model.selectedRow {
            ChronoCard {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Text(TimelineStrings.selectedEntry)
                        .chronoFont(.label)
                        .foregroundStyle(theme.colors.textSecondary)
                        .accessibilityAddTraits(.isHeader)
                    heading(row)
                    figures(row)
                    if !row.pauses.isEmpty { pauses(row.pauses) }
                    if let notes = row.notes, !notes.isEmpty { section(TrackerViewStrings.notes, notes) }
                    overlaps
                    actions(row)
                }
            }
        }
    }

    private func heading(_ row: LogRow) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ForEach(model.tags(of: row.tagIDs)) { tag in
                TagPill(name: tag.name, colorHex: tag.colorHex, size: .compact)
            }
            Text(row.title.isEmpty ? TrackerViewStrings.untitled : row.title)
                .chronoFont(.bodyEmphasis)
        }
    }

    private func figures(_ row: LogRow) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            section(
                TimelineStrings.timeRange,
                [
                    format.spokenDay(DayKey(row.startedAt, calendar: model.calendar)),
                    format.range(row.startedAt, row.endedAt(at: model.now)),
                ].joined(separator: "\n"))
            section(TimelineStrings.duration, format.compact(row.activeDuration(at: model.now)))
        }
    }

    private func pauses(_ pauses: [Pause]) -> some View {
        let lines = pauses.map { pause in
            let kind = pause.kind == .idle ? TrackerViewStrings.idlePause : TrackerViewStrings.manualPause
            return [format.range(pause.startedAt, pause.endedAt), kind].joined(separator: " · ")
        }
        return section(TrackerViewStrings.pauses, lines.joined(separator: "\n"))
    }

    private func section(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(name)
                .chronoFont(.label)
                .foregroundStyle(theme.colors.textSecondary)
            Text(value)
                .chronoFont(.caption)
                .textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var overlaps: some View {
        let others = model.selectionOverlaps
        if !others.isEmpty {
            let names = others.map { other in
                let title = other.title.isEmpty ? TrackerViewStrings.untitled : other.title
                return TimelineStrings.overlapItem(title, format.range(other.startedAt, other.endedAt(at: model.now)))
            }
            Label(
                TimelineStrings.overlapsWith(names.formatted(.list(type: .and).locale(locale))),
                systemImage: TimelineSymbol.overlap
            )
            .chronoFont(.caption)
        }
    }

    private func actions(_ row: LogRow) -> some View {
        VStack(spacing: Spacing.sm) {
            switch row {
            case .entry(let entry):
                action(TrackerViewStrings.editEntry, TimelineSymbol.edit, TimelineAccessibilityID.inspectorEdit) {
                    model.edit(row)
                }
                action(
                    TimelineStrings.duplicate, TimelineSymbol.duplicate, TimelineAccessibilityID.inspectorDuplicate
                ) { model.duplicate(entry) }
                action(TrackerViewStrings.deleteEntry, TimelineSymbol.delete, TimelineAccessibilityID.inspectorDelete) {
                    model.requestDelete(entry)
                }
            case .session:
                action(TrackerViewStrings.editSession, TimelineSymbol.edit, TimelineAccessibilityID.inspectorEdit) {
                    model.edit(row)
                }
                action(
                    TrackerViewStrings.discardSession, TimelineSymbol.delete, TimelineAccessibilityID.inspectorDiscard
                ) { model.controls.requestDiscard() }
            }
        }
    }

    private func action(_ title: String, _ symbol: String, _ id: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label(title, systemImage: symbol).frame(maxWidth: .infinity)
        }
        .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
        .accessibilityIdentifier(id)
    }
}
