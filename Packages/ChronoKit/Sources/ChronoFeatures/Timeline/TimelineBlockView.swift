import ChronoCore
import ChronoDesign
import SwiftUI

/// One block: title, time, first line of the notes, its pauses as gaps, an overlap mark, and for the running
/// session the live clock (spec timeline D6, D7, D13, D14).
struct TimelineBlockView: View {
    private enum Layout {
        static let timeFrom: CGFloat = 34
        static let notesFrom: CGFloat = 54
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TimelineViewModel
    let block: TimelineBlock
    let height: CGFloat
    let hourHeight: CGFloat

    private var row: LogRow { block.row }
    private var format: TimelineFormat { TimelineFormat(locale: locale, calendar: model.calendar) }
    private var title: String { row.title.isEmpty ? TrackerViewStrings.untitled : row.title }
    private var isLive: Bool {
        if case .session = row { true } else { false }
    }

    private var emphasis: BlockSurface.Emphasis {
        if model.selection == row.id || isLive { return .outlined }
        return model.isDimmed(row) ? .dimmed : .regular
    }

    var body: some View {
        let tagHex = model.tags(of: row.tagIDs).first?.colorHex
        Button {
            model.selection = row.id
        } label: {
            ZStack(alignment: .topLeading) {
                gaps
                text.padding(.horizontal, Spacing.sm).padding(.vertical, Spacing.xxs)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
            .modifier(BlockSurface(color: BlockSurface.color(tagHex: tagHex, in: theme), emphasis: emphasis))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture(count: 2).onEnded { model.edit(row) })
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(model.selection == row.id ? .isSelected : [])
        .accessibilityIdentifier(TimelineAccessibilityID.block)
    }

    private var gaps: some View {
        ForEach(block.gaps, id: \.lowerBound) { gap in
            theme.colors.surfaceBase
                .frame(height: CGFloat(gap.upperBound - gap.lowerBound) * hourHeight)
                .offset(y: CGFloat(gap.lowerBound - block.startHour) * hourHeight)
        }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Spacing.xs) {
                if model.overlaps(row) {
                    Image(systemName: TimelineSymbol.overlap)
                }
                Text(title).chronoFont(.caption).lineLimit(1)
            }
            if height >= Layout.timeFrom {
                if isLive {
                    live
                } else {
                    Text(format.range(row.startedAt, row.endedAt(at: model.now)))
                        .chronoFont(.micro)
                        .lineLimit(1)
                }
            }
            if height >= Layout.notesFrom, let note = row.notes?.split(whereSeparator: \.isNewline).first {
                Text(String(note)).chronoFont(.micro).lineLimit(1)
            }
        }
    }

    /// Only this ticks by the second (NFR QA2).
    private var live: some View {
        HStack(spacing: Spacing.xs) {
            Text(TimelineStrings.live).chronoFont(.label)
            if case .session(let session) = row, session.isRunning {
                TimelineView(.periodic(from: session.firstStartedAt, by: 1)) { _ in clock }
            } else {
                clock
            }
        }
    }

    private var clock: some View {
        Text(row.activeDuration(at: model.now).formatted(DurationFormat.clock))
            .chronoFont(.monoCaption)
            .lineLimit(1)
    }

    private var spoken: String {
        var parts = [
            title, format.range(row.startedAt, row.endedAt(at: model.now)),
            format.compact(row.activeDuration(at: model.now)),
        ]
        parts += model.tags(of: row.tagIDs).map(\.name)
        if isLive { parts.append(TimelineStrings.live) }
        if model.overlaps(row) { parts.append(TimelineStrings.overlapsAnother) }
        return parts.joined(separator: ", ")
    }
}
