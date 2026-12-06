import ChronoCore
import ChronoDesign
import SwiftUI

/// "Snapshots History": every snapshot with its kind and size, and what you can do with it (spec D2, D6).
struct HistoryCard: View {
    @Environment(\.chronoTheme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    @Bindable var model: PortabilityViewModel
    @State private var deleting: Snapshot?
    @State private var copy: (snapshot: Snapshot, data: Data)?
    @State private var isSaving = false

    var body: some View {
        ChronoCard {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                CardHeader(
                    symbol: PortabilitySymbol.history, title: PortabilityViewStrings.historyTitle,
                    subtitle: PortabilityViewStrings.stored(model.snapshots.count))
                if model.snapshots.isEmpty {
                    EmptyState(
                        symbol: PortabilitySymbol.empty, title: PortabilityViewStrings.emptyTitle,
                        message: PortabilityViewStrings.emptyMessage)
                } else {
                    ForEach(model.snapshots) { snapshot in
                        row(snapshot)
                        CardDivider()
                    }
                    total
                }
            }
        }
        .accessibilityIdentifier(PortabilityAccessibilityID.history)
        .confirmationDialog(
            PortabilityViewStrings.deleteTitle,
            isPresented: Binding(get: { deleting != nil }, set: { _ in deleting = nil }),
            presenting: deleting
        ) { snapshot in
            Button(PortabilityViewStrings.delete, role: .destructive) { Task { await model.delete(snapshot) } }
        } message: { _ in
            Text(PortabilityViewStrings.deleteMessage)
        }
        .fileExporter(
            isPresented: $isSaving, document: SavedFile(data: copy?.data ?? Data()),
            contentType: SavedFile.sqlite, defaultFilename: copy?.snapshot.name ?? ""
        ) { result in
            model.saveFinished(result)
            copy = nil
        }
    }

    private func row(_ snapshot: Snapshot) -> some View {
        let when = snapshot.date.formatted(Self.style(locale: locale, timeZone: timeZone))
        return HStack(spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(when)
                    .chronoFont(.bodyEmphasis)
                Text(PortabilityViewStrings.kind(snapshot.kind))
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            Spacer(minLength: Spacing.md)
            Text(snapshot.byteCount.formatted(.byteCount(style: .file)))
                .chronoFont(.monoCaption)
                .foregroundStyle(theme.colors.textSecondary)
            Button(PortabilityViewStrings.restore, systemImage: PortabilitySymbol.restore) {
                Task { await model.beginRestore(.snapshot(snapshot)) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.chronoIcon(size: .compact))
            .disabled(model.isWorking)
            .help(PortabilityViewStrings.restoreLabel(when))
            .accessibilityLabel(PortabilityViewStrings.restoreLabel(when))
            .accessibilityIdentifier(PortabilityAccessibilityID.rowRestore)
            menu(snapshot)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(PortabilityAccessibilityID.row)
    }

    private func menu(_ snapshot: Snapshot) -> some View {
        Menu {
            Button(PortabilityViewStrings.saveCopy) {
                Task {
                    guard let data = await model.copy(of: snapshot) else { return }
                    copy = (snapshot, data)
                    isSaving = true
                }
            }
            Divider()
            Button(PortabilityViewStrings.delete, role: .destructive) { deleting = snapshot }
        } label: {
            Image(systemName: PortabilitySymbol.more)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel(PortabilityViewStrings.moreActions)
        .accessibilityIdentifier(PortabilityAccessibilityID.rowMenu)
    }

    private var total: some View {
        HStack {
            Text(PortabilityViewStrings.totalSize)
                .chronoFont(.caption)
                .foregroundStyle(theme.colors.textSecondary)
            Spacer()
            Text(model.totalBytes.formatted(.byteCount(style: .file)))
                .chronoFont(.monoCaption)
                .accessibilityIdentifier(PortabilityAccessibilityID.total)
        }
    }

    private static func style(locale: Locale, timeZone: TimeZone) -> Date.FormatStyle {
        Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale, timeZone: timeZone)
    }
}
