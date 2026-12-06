import ChronoCore
import ChronoDesign
import SwiftUI
import UniformTypeIdentifiers

/// "Portable Data Export": a format, a range, what to include (spec data-portability D7–D10).
struct ExportCard: View {
    private enum RangeChoice: Hashable, CaseIterable {
        case allTime, last30Days, thisQuarter, custom
    }

    @Environment(\.chronoTheme) private var theme
    @Environment(\.calendar) private var calendar
    @Bindable var model: PortabilityViewModel
    @State private var choice = RangeChoice.allTime
    @State private var from = Date.distantPast
    @State private var to = Date.distantPast
    @State private var file: ExportFile?
    @State private var isSaving = false

    private static let defaultSpanDays = 6

    private var isSQLite: Bool { model.options.format == .sqlite }

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                ScheduleCardHeader(
                    symbol: PortabilitySymbol.export, title: PortabilityViewStrings.exportTitle,
                    subtitle: PortabilityViewStrings.exportSubtitle)
                formats
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    range
                    includes
                }
                .disabled(isSQLite)
                if isSQLite {
                    Text(PortabilityViewStrings.sqliteNote)
                        .chronoFont(.caption)
                        .foregroundStyle(theme.colors.textSecondary)
                }
                exportButton
            }
        }
        .onAppear {
            // The custom range starts as the last week, ending today.
            to = model.now
            from = calendar.date(byAdding: .day, value: -Self.defaultSpanDays, to: model.now) ?? model.now
        }
        .fileExporter(
            isPresented: $isSaving, document: PortabilityFile(data: file?.data ?? Data()),
            contentType: file.map { Self.contentType($0.format) } ?? .data,
            defaultFilename: file?.fileName ?? ""
        ) { _ in file = nil }
    }

    private var formats: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(PortabilityViewStrings.formatTitle)
                .chronoFont(.bodyEmphasis)
            HStack(spacing: Spacing.lg) {
                ForEach(ExportFormat.allCases, id: \.self) { format in
                    Button {
                        model.options.format = format
                    } label: {
                        ScheduleTile(
                            title: Self.name(format), value: Self.detail(format),
                            isSelected: model.options.format == format)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(model.options.format == format ? .isSelected : [])
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(PortabilityAccessibilityID.format)
        }
    }

    private var range: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            ScheduleRow(title: PortabilityViewStrings.rangeTitle, detail: "") {
                Picker(PortabilityViewStrings.rangeTitle, selection: $choice) {
                    Text(PortabilityViewStrings.allTime).tag(RangeChoice.allTime)
                    Text(PortabilityViewStrings.last30Days).tag(RangeChoice.last30Days)
                    Text(PortabilityViewStrings.thisQuarter).tag(RangeChoice.thisQuarter)
                    Text(PortabilityViewStrings.custom).tag(RangeChoice.custom)
                }
                .labelsHidden()
                .fixedSize()
                .accessibilityIdentifier(PortabilityAccessibilityID.range)
            }
            if choice == .custom {
                HStack(spacing: Spacing.xl) {
                    DatePicker(PortabilityViewStrings.from, selection: $from, displayedComponents: .date)
                    DatePicker(PortabilityViewStrings.to, selection: $to, displayedComponents: .date)
                }
                .chronoFont(.caption)
            }
        }
        .onChange(of: choice) { applyRange() }
        .onChange(of: from) { applyRange() }
        .onChange(of: to) { applyRange() }
    }

    private var includes: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Toggle(PortabilityViewStrings.includeTags, isOn: $model.options.includeTags)
                .accessibilityIdentifier(PortabilityAccessibilityID.includeTags)
            Toggle(PortabilityViewStrings.includeNotes, isOn: $model.options.includeNotes)
                .accessibilityIdentifier(PortabilityAccessibilityID.includeNotes)
            Toggle(PortabilityViewStrings.includePauses, isOn: $model.options.includePauses)
                .accessibilityIdentifier(PortabilityAccessibilityID.includePauses)
        }
        .toggleStyle(.checkbox)
        .chronoFont(.body)
    }

    private var exportButton: some View {
        HStack {
            Spacer()
            Button(PortabilityViewStrings.export, systemImage: PortabilitySymbol.export) {
                Task {
                    file = await model.makeExport()
                    isSaving = file != nil
                }
            }
            .buttonStyle(ChronoButtonStyle(.primary, shape: .rounded))
            .disabled(model.isWorking)
            .accessibilityIdentifier(PortabilityAccessibilityID.export)
        }
    }

    private func applyRange() {
        switch choice {
        case .allTime: model.options.range = .allTime
        case .last30Days: model.options.range = .last30Days
        case .thisQuarter: model.options.range = .thisQuarter
        case .custom:
            model.options.range = .custom(from: DayKey(from, calendar: calendar), to: DayKey(to, calendar: calendar))
        }
    }

    private static func name(_ format: ExportFormat) -> String {
        switch format {
        case .json: "JSON"
        case .csv: "CSV"
        case .sqlite: "SQLite"
        case .markdown: "Markdown"
        }
    }

    private static func detail(_ format: ExportFormat) -> String {
        switch format {
        case .json: PortabilityViewStrings.jsonDetail
        case .csv: PortabilityViewStrings.csvDetail
        case .sqlite: PortabilityViewStrings.sqliteDetail
        case .markdown: PortabilityViewStrings.markdownDetail
        }
    }

    private static func contentType(_ format: ExportFormat) -> UTType {
        switch format {
        case .json: .json
        case .csv: .commaSeparatedText
        case .markdown: PortabilityFile.markdown
        case .sqlite: PortabilityFile.sqlite
        }
    }
}
