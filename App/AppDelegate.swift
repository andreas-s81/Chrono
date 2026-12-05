import AppKit
import ChronoCore
import os

/// AppKit lifecycle: opens the database at launch, keeps running when the window closes, and checkpoints the
/// database on quit.
/// `menu-bar` attaches the status item here later.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let startup = Startup.open(AppConfiguration(arguments: ProcessInfo.processInfo.arguments))

    /// Closing the main window leaves Chrono running with its Dock icon (spec app-shell, resolved decision 2).
    /// SwiftUI would otherwise quit an app whose only scene is a single `Window` when that window closes.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard case .ready(let dependencies) = startup else { return }
        do {
            try dependencies.database.checkpoint()
        } catch {
            logger.error("Checkpoint on quit failed: \(error, privacy: .public)")  // never blocks quitting
        }
    }

    private let logger = Logger(subsystem: "local.chrono.Chrono", category: "app")
}
