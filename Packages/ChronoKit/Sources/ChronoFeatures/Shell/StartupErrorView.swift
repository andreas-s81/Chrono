import AppKit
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
public struct StartupErrorView: View {
    private let failure: StartupFailure

    public init(failure: StartupFailure) {
        self.failure = failure
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(failure.headline, systemImage: "exclamationmark.triangle.fill")
                .font(.title2.weight(.semibold))
            Text(failure.explanation)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            DisclosureGroup("Details") {
                Text(failure.details)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Spacer()
                Button("Quit Chrono") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 520)
        .accessibilityIdentifier("startup.error")
    }
}

#Preview {
    StartupErrorView(
        failure: StartupFailure(
            path: "~/Library/Containers/local.chrono.Chrono/Data/Library/Application Support/Chrono/chrono.sqlite",
            underlying: "SQLite error 26: file is not a database"))
}
