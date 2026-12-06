import ChronoCore
import ChronoDesign
import SwiftUI

/// "Days Off" (spec schedule D30): the marked ranges, the counts per year and the Add… sheet. It writes at once; it is
/// not part of the draft and Save.
struct DaysOffCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Bindable var model: DaysOffViewModel

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                CardHeader(symbol: ScheduleSymbol.daysOff, title: DayOffStrings.title, subtitle: DayOffStrings.subtitle)
                {
                    Button(DayOffStrings.add) { Task { await model.beginAdding() } }
                        .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
                        .accessibilityIdentifier(ScheduleAccessibilityID.daysOffAdd)
                }
                list
                ForEach(model.yearCounts) { year in
                    Text(model.line(of: year))
                        .chronoFont(.monoCaption)
                        .foregroundStyle(theme.colors.textSecondary)
                }
            }
        }
        .sheet(isPresented: $model.isAdding) { DaysOffSheet(model: model) }
        .alert(DayOffStrings.failedTitle, isPresented: hasFailed, presenting: model.failure) { _ in
        } message: { message in
            Text(message)
        }
    }

    private var hasFailed: Binding<Bool> {
        Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } })
    }

    @ViewBuilder private var list: some View {
        if model.rows.isEmpty {
            Text(DayOffStrings.none)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
        } else {
            VStack(alignment: .leading, spacing: Spacing.md) {
                ForEach(model.rows) { row in self.row(row) }
            }
            .accessibilityIdentifier(ScheduleAccessibilityID.daysOffList)
        }
    }

    private func row(_ row: DayOffRow) -> some View {
        let title = model.title(of: row, locale: locale)
        return HStack(spacing: Spacing.md) {
            Image(systemName: DayOffStrings.symbol(row.kind))
                .foregroundStyle(theme.colors.accentPrimary)
                .accessibilityHidden(true)
            Text(title)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textPrimary)
                .accessibilityIdentifier(ScheduleAccessibilityID.daysOffRow(row.first))
            Spacer(minLength: Spacing.md)
            Button {
                Task { await model.remove(row) }
            } label: {
                Image(systemName: ScheduleSymbol.remove)
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.colors.textSecondary)
            .help(DayOffStrings.remove)
            .accessibilityLabel(DayOffStrings.removeLabel(title))
            .accessibilityIdentifier(ScheduleAccessibilityID.daysOffRemove(row.first))
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .background(theme.colors.surfaceLow, in: Capsule())
    }
}

/// The sheet that marks a range: kind, from, to, and a line that says what will happen.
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
            .accessibilityIdentifier(ScheduleAccessibilityID.daysOffKind)
            HStack(spacing: Spacing.xl) {
                DatePicker(PortabilityViewStrings.from, selection: $model.from, displayedComponents: .date)
                    .accessibilityIdentifier(ScheduleAccessibilityID.daysOffFrom)
                DatePicker(
                    PortabilityViewStrings.to, selection: $model.to, in: model.from..., displayedComponents: .date
                )
                .accessibilityIdentifier(ScheduleAccessibilityID.daysOffTo)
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
                .accessibilityIdentifier(ScheduleAccessibilityID.daysOffPreview)
        }
        if let warning = model.entriesWarning {
            Label(warning, systemImage: ScheduleSymbol.warning)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.statusWarning)
                .accessibilityIdentifier(ScheduleAccessibilityID.daysOffWarning)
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
                .accessibilityIdentifier(ScheduleAccessibilityID.daysOffConfirm)
        }
    }

    private enum Layout {
        static let minWidth: CGFloat = 460
    }
}
