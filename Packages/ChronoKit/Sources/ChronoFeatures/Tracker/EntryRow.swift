import ChronoCore
import ChronoDesign
import SwiftUI

/// One row of the log: resume, title with tags, time range, duration and actions (spec tracker D13, D16).
struct EntryRow: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: TrackerViewModel
    let row: LogRow

    private var title: String {
        let typed =
            switch row {
            case .entry(let entry): entry.title
            case .session(let session): session.title
            }
        return typed.isEmpty ? TrackerViewStrings.untitled : typed
    }

    var body: some View {
        HStack(spacing: Spacing.lg) {
            leading
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                HStack(spacing: Spacing.md) {
                    Text(title)
                        .chronoFont(.bodyEmphasis)
                        .foregroundStyle(theme.colors.textPrimary)
                        .lineLimit(1)
                    ForEach(model.tags(of: row.tagIDs)) { tag in
                        TagPill(name: tag.name, colorHex: tag.colorHex, size: .compact)
                    }
                }
                Text(detail)
                    .chronoFont(.monoCaption)
                    .foregroundStyle(theme.colors.textMuted)
                    .lineLimit(1)
            }
            Spacer(minLength: Spacing.lg)
            duration
            actions
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .accessibilityIdentifier(TrackerAccessibilityID.row)
    }

    @ViewBuilder private var leading: some View {
        switch row {
        case .entry(let entry):
            Button(TrackerViewStrings.resumeEntry, systemImage: TrackerSymbol.resume) {
                Task { await model.controls.resume(entry: entry) }
            }
            .buttonStyle(.chronoIcon(size: .compact))
            .accessibilityIdentifier(TrackerAccessibilityID.resumeRow)
        case .session(let session):
            Button(
                session.isRunning ? TrackerStrings.pause : TrackerStrings.resume,
                systemImage: session.isRunning ? TrackerSymbol.pause : TrackerSymbol.play
            ) {
                Task { await model.controls.toggle() }
            }
            .buttonStyle(.chronoIcon(size: .compact))
        }
    }

    /// "14:18 – Present · In Progress", or "13:00 – 14:15 · first line of the notes".
    private var detail: String {
        let start = time(row.startedAt)
        switch row {
        case .entry(let entry):
            let range = TrackerViewStrings.range(start, time(entry.endedAt))
            let note = entry.notes?.split(whereSeparator: \.isNewline).first.map(String.init)
            return [range, note].compactMap(\.self).joined(separator: " · ")
        case .session(let session):
            let state = session.isRunning ? TrackerViewStrings.inProgress : TrackerViewStrings.paused
            return [TrackerViewStrings.range(start, TrackerViewStrings.present), state].joined(separator: " · ")
        }
    }

    private func time(_ date: Date) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        style.timeZone = model.calendar.timeZone
        return date.formatted(style)
    }

    @ViewBuilder private var duration: some View {
        if case .session(let session) = row, session.isRunning {
            TimelineView(.periodic(from: session.firstStartedAt, by: 1)) { _ in clock }
        } else {
            clock
        }
    }

    private var clock: some View {
        Text(row.activeDuration(at: model.now).formatted(DurationFormat.clock))
            .chronoFont(.monoCaption)
            .foregroundStyle(theme.colors.textPrimary)
    }

    private var actions: some View {
        HStack(spacing: Spacing.xs) {
            Button(TrackerViewStrings.editEntry, systemImage: TrackerSymbol.edit) { model.edit(row) }
                .buttonStyle(.chronoIcon(size: .compact))
                .accessibilityIdentifier(TrackerAccessibilityID.editRow)
            Menu(TrackerViewStrings.moreActions, systemImage: TrackerSymbol.more) {
                menuItems
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityIdentifier(TrackerAccessibilityID.rowMenu)
        }
    }

    @ViewBuilder private var menuItems: some View {
        Button(TrackerViewStrings.editEntry) { model.edit(row) }
        switch row {
        case .entry(let entry):
            Button(TrackerViewStrings.resumeEntry) { Task { await model.controls.resume(entry: entry) } }
            Button(TrackerViewStrings.deleteEntry, role: .destructive) { model.requestDelete(entry) }
        case .session:
            Button(TrackerViewStrings.discardSession, role: .destructive) { model.controls.requestDiscard() }
        }
    }
}
