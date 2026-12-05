import AppKit
import ChronoDesign
import SwiftUI

/// Why Chrono couldn't start: the database at `path` couldn't be opened or migrated.
public struct StartupFailure: Sendable, Equatable {
    public let path: String
    public let underlying: String

    public init(path: String, underlying: String) {
        self.path = path
        self.underlying = underlying
    }

    public var headline: String { "Chrono can't open its database" }

    public var explanation: String {
        "The file at \(path) couldn't be opened. Chrono didn't change it. "
            + "Quit, then make a copy of the file before trying anything else."
    }

    public var details: String { underlying }
}

/// Shown instead of the workspace when the database can't be opened. Never offers to reset or delete data.
/// It always uses the default theme: with no database, the saved theme choice can't be read.
public struct StartupErrorView: View {
    private let failure: StartupFailure
    private let theme = ChronoTheme.obsidian

    public init(failure: StartupFailure) {
        self.failure = failure
    }

    public var body: some View {
        let colors = theme.colors
        VStack(alignment: .leading, spacing: Spacing.xl) {
            Label(failure.headline, systemImage: "exclamationmark.triangle.fill")
                .chronoFont(.sectionHeader)
                .symbolRenderingMode(.palette)
                .foregroundStyle(colors.statusWarning, colors.textPrimary)
            Text(failure.explanation)
                .chronoFont(.body)
                .foregroundStyle(colors.textSecondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            DisclosureGroup("Details") {
                Text(failure.details)
                    .chronoFont(.monoCaption)
                    .foregroundStyle(colors.textSecondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .chronoFont(.body)
            .foregroundStyle(colors.textSecondary)
            HStack {
                Spacer()
                Button("Quit Chrono") { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.chrono(.primary))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Spacing.xxxl)
        .frame(width: 520)
        .background(colors.surfaceBase)
        .chronoTheme(theme)
        .accessibilityIdentifier("startup.error")
    }
}

#Preview {
    StartupErrorView(
        failure: StartupFailure(
            path: "~/Library/Containers/local.chrono.Chrono/Data/Library/Application Support/Chrono/chrono.sqlite",
            underlying: "SQLite error 26: file is not a database"))
}
