import ChronoCore
import ChronoDesign
import SwiftUI

/// Backup & Export (spec data-portability): automatic snapshots, the history, restore and exports.
public struct PortabilityScreen: View {
    @Environment(\.chronoTheme) private var theme
    @Bindable private var model: PortabilityViewModel
    private let reveal: () -> Void
    @State private var isChoosingFile = false

    /// `reveal` shows the backup folder in Finder; the app supplies it.
    public init(model: PortabilityViewModel, reveal: @escaping () -> Void) {
        self.model = model
        self.reveal = reveal
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            header
            banners
            ScrollView {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Spacing.xl) {
                        VStack(spacing: Spacing.xl) { cards }
                        HistoryCard(model: model).frame(maxWidth: Self.historyWidth)
                    }
                    VStack(spacing: Spacing.xl) {
                        cards
                        HistoryCard(model: model)
                    }
                }
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.hidden)
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(theme.colors.surfaceBase)
        .task { await model.load() }
        // The scheduler changed the folder: show it.
        .task(id: model.scheduler.revision) { await model.reload() }
        .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.data]) { result in
            if case .success(let url) = result { Task { await model.beginRestore(.file(url)) } }
        }
        .alert(
            PortabilityViewStrings.restoreTitle, isPresented: Binding(get: { model.restore != nil }, set: { _ in }),
            presenting: model.restore
        ) { _ in
            Button(PortabilityViewStrings.quitAndRestore, role: .destructive) { Task { await model.confirmRestore() } }
            Button(SharedStrings.cancel, role: .cancel) { Task { await model.cancelRestore() } }
        } message: { request in
            Text(Self.message(for: request))
        }
    }

    /// Whole paragraphs, each a complete sentence of its own, so no grammar joins them (NFR MN5).
    private static func message(for request: RestoreRequest) -> String {
        var paragraphs = [PortabilityViewStrings.restoreMessage(request.entryCount)]
        if request.replacesRunningSession { paragraphs.append(PortabilityViewStrings.restoreRunning) }
        if request.restoresSession { paragraphs.append(PortabilityViewStrings.restoresTimer) }
        return paragraphs.joined(separator: paragraphBreak)
    }

    private static let paragraphBreak = "\n\n"

    private static let historyWidth: CGFloat = 380

    @ViewBuilder private var cards: some View {
        BackupCard(model: model, reveal: reveal)
        ExportCard(model: model)
    }

    private var header: some View {
        HStack(spacing: Spacing.xl) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(ShellStrings.backupAndExport)
                    .chronoFont(.sectionHeader)
                    .accessibilityAddTraits(.isHeader)
                Text(PortabilityViewStrings.subtitle)
                    .chronoFont(.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            Spacer()
            Button(PortabilityViewStrings.restoreFromFile, systemImage: PortabilitySymbol.restoreFile) {
                isChoosingFile = true
            }
            .buttonStyle(ChronoButtonStyle(.secondary, shape: .rounded))
            .disabled(model.isWorking)
            .accessibilityIdentifier(PortabilityAccessibilityID.restoreFile)
            Button(PortabilityViewStrings.runBackupNow, systemImage: PortabilitySymbol.runNow) {
                Task { await model.runBackupNow() }
            }
            .buttonStyle(ChronoButtonStyle(.primary, shape: .rounded))
            .disabled(model.isWorking)
            .accessibilityIdentifier(PortabilityAccessibilityID.runNow)
        }
    }

    @ViewBuilder private var banners: some View {
        if let notice = model.notice {
            banner(
                notice, symbol: PortabilitySymbol.done, color: theme.colors.statusSuccess,
                id: PortabilityAccessibilityID.notice, dismiss: nil)
        }
        if let failure = model.shownFailure {
            banner(
                failure, symbol: PortabilitySymbol.warning, color: theme.colors.statusDanger,
                id: PortabilityAccessibilityID.failure
            ) {
                model.dismissFailure()
            }
        }
    }

    private func banner(_ text: String, symbol: String, color: Color, id: String, dismiss: (() -> Void)?) -> some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: symbol)
                .accessibilityHidden(true)
            Text(text)
                .chronoFont(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let dismiss {
                Button(SharedStrings.ok, action: dismiss)
                    .buttonStyle(ChronoButtonStyle(.secondary))
            }
        }
        .foregroundStyle(color)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }
}
