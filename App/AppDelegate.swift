import AppKit
import ChronoCore
import os

/// AppKit lifecycle: opens the database at launch and checkpoints it on quit.
/// `menu-bar` attaches the status item here later.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let startup = Startup.open(AppConfiguration(arguments: ProcessInfo.processInfo.arguments))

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
