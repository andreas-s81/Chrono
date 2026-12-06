import ChronoCore
import ChronoDesign
import SwiftUI
import UniformTypeIdentifiers

/// "Portable Data Export": a format, a range, what to include (spec data-portability D7–D10).
struct ExportCard: View {
    @Environment(\.chronoTheme) private var theme
    @Bindable var model: PortabilityViewModel
    @State private var file: ExportFile?
    @State private var isSaving = false

    private var isSQLite: Bool { model.options.format == .sqlite }

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                CardHeader(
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
        .fileExporter(
            isPresented: $isSaving, document: SavedFile(data: file?.data ?? Data()),
            contentType: file.map { Self.contentType($0.format) } ?? .data,
            defaultFilename: file?.fileName ?? ""
        ) { result in
            model.saveFinished(result)
            file = nil
        }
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
                        ChoiceTile(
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
            SettingRow(title: PortabilityViewStrings.rangeTitle, detail: "") {
                Picker(PortabilityViewStrings.rangeTitle, selection: $model.rangeChoice) {
                    Text(PortabilityViewStrings.allTime).tag(ExportRangeChoice.allTime)
                    Text(PortabilityViewStrings.last30Days).tag(ExportRangeChoice.last30Days)
                    Text(PortabilityViewStrings.thisQuarter).tag(ExportRangeChoice.thisQuarter)
                    Text(PortabilityViewStrings.custom).tag(ExportRangeChoice.custom)
                }
                .labelsHidden()
                .fixedSize()
                .accessibilityIdentifier(PortabilityAccessibilityID.range)
            }
            if model.rangeChoice == .custom {
                HStack(spacing: Spacing.xl) {
                    DatePicker(PortabilityViewStrings.from, selection: $model.customFrom, displayedComponents: .date)
                    DatePicker(PortabilityViewStrings.to, selection: $model.customTo, displayedComponents: .date)
                }
                .chronoFont(.caption)
            }
        }
    }

    private var includes: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Toggle(PortabilityViewStrings.includeTags, isOn: $model.options.includeTags)
                .accessibilityIdentifier(PortabilityAccessibilityID.includeTags)
            Toggle(PortabilityViewStrings.includeNotes, isOn: $model.options.includeNotes)
                .accessibilityIdentifier(PortabilityAccessibilityID.includeNotes)
            Toggle(PortabilityViewStrings.includePauses, isOn: $model.options.includePauses)
                .accessibilityIdentifier(PortabilityAccessibilityID.includePauses)
            Toggle(PortabilityViewStrings.includeDaysOff, isOn: $model.options.includeDaysOff)
                .disabled(model.options.format == .csv)
                .accessibilityIdentifier(PortabilityAccessibilityID.includeDaysOff)
            if model.options.format == .csv {
                Text(PortabilityViewStrings.daysOffNotInCSV)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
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
        case .markdown: SavedFile.markdown
        case .sqlite: SavedFile.sqlite
        }
    }
}
