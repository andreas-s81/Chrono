import ChronoCore
import ChronoDesign
import SwiftUI

/// "Days Off · 2026" in the side column (spec timeline D25): the selected day's year, its marked ranges with Remove,
/// and its counts. A row's dates select its first day. It writes at once.
struct DaysOffCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    let model: DaysOffViewModel
    /// The selected day's year: the card follows it.
    let year: Int
    let select: (DayKey) -> Void

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(TimelineStrings.daysOffTitle(year))
                    .chronoFont(.label)
                    .foregroundStyle(theme.colors.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                list
                if let line = model.countsLine {
                    Text(line)
                        .chronoFont(.monoCaption)
                        .foregroundStyle(theme.colors.textSecondary)
                        .accessibilityIdentifier(TimelineAccessibilityID.daysOffCounts)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: year) { await model.run(year: year) }
        .accessibilityIdentifier(TimelineAccessibilityID.daysOffCard)
    }

    @ViewBuilder private var list: some View {
        if model.rows.isEmpty {
            Text(TimelineStrings.noDaysOff(year))
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
        } else {
            ForEach(model.rows) { row in self.row(row) }
        }
    }

    private func row(_ row: DayOffRow) -> some View {
        let title = model.title(of: row, locale: locale)
        return HStack(spacing: Spacing.md) {
            Button {
                select(row.first)
            } label: {
                Label(title, systemImage: DayOffStrings.symbol(row.kind))
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(TimelineStrings.showDay)
            .accessibilityIdentifier(TimelineAccessibilityID.daysOffRow(row.first))
            Button {
                Task { await model.remove(row) }
            } label: {
                Image(systemName: TimelineSymbol.remove)
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.colors.textSecondary)
            .help(DayOffStrings.remove)
            .accessibilityLabel(DayOffStrings.removeLabel(title))
            .accessibilityIdentifier(TimelineAccessibilityID.daysOffRemove(row.first))
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .background(theme.colors.surfaceLow, in: Capsule())
    }
}

/// The day-off sheet (spec timeline D24): kind, from, to, and a line that says what will happen.
struct DaysOffSheet: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Bindable var model: DaysOffViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            Text(DayOffStrings.sheetTitle)
                .chronoFont(.sectionHeader)
                .foregroundStyle(theme.colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Picker(DayOffStrings.kind, selection: $model.kind) {
                ForEach(DayOffKind.allCases, id: \.self) { kind in
                    Label(DayOffStrings.name(kind), systemImage: DayOffStrings.symbol(kind)).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier(TimelineAccessibilityID.daysOffKind)
            HStack(spacing: Spacing.xl) {
                DatePicker(PortabilityViewStrings.from, selection: $model.from, displayedComponents: .date)
                    .accessibilityIdentifier(TimelineAccessibilityID.daysOffFrom)
                DatePicker(
                    PortabilityViewStrings.to, selection: $model.to, in: model.from..., displayedComponents: .date
                )
                .accessibilityIdentifier(TimelineAccessibilityID.daysOffTo)
            }
            .chronoFont(.caption)
            summary
            buttons
        }
        .padding(Spacing.huge)
        .frame(minWidth: Layout.minWidth)
        .task(id: model.from) {
            if model.to < model.from { model.to = model.from }
            await model.refreshPlan()
        }
        .task(id: model.to) { await model.refreshPlan() }
    }

    @ViewBuilder private var summary: some View {
        if let line = model.previewLine(locale: locale) {
            Text(line)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(TimelineAccessibilityID.daysOffPreview)
        }
        if let warning = model.entriesWarning {
            Label(warning, systemImage: TimelineSymbol.overlap)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.statusWarning)
                .accessibilityIdentifier(TimelineAccessibilityID.daysOffWarning)
        }
    }

    private var buttons: some View {
        HStack {
            Spacer()
            Button(SharedStrings.cancel) { dismiss() }
                .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
                .keyboardShortcut(.cancelAction)
            Button(DayOffStrings.mark) { Task { await model.add() } }
                .buttonStyle(ChronoButtonStyle(.primary, shape: .rounded))
                .keyboardShortcut(.defaultAction)
                .disabled(!model.canAdd)
                .accessibilityIdentifier(TimelineAccessibilityID.daysOffMark)
        }
    }

    private enum Layout {
        static let minWidth: CGFloat = 460
    }
}
