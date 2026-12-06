import AppKit
import ChronoCore
import os

/// AppKit lifecycle: opens the database at launch, keeps running when the window closes, and checkpoints the
/// database on quit.
/// The menu-bar status item is created here, once the app has finished launching.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let startup = Startup.open(AppConfiguration(arguments: AppDelegate.launchArguments))

    /// The test options (`-ChronoInMemoryStore` and the ones that need it) only count in a Debug build, which is what
    /// the UI tests run. A Release build ignores them, so a stray argument can never start a session whose writes
    /// vanish at quit.
    private static var launchArguments: [String] {
        #if DEBUG
            ProcessInfo.processInfo.arguments
        #else
            []
        #endif
    }

    /// The automatic backups run for the app's lifetime, whether or not the Backup & Export screen is open.
    private var backups: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard case .ready(let dependencies) = startup else { return }
        dependencies.menuBar.install()
        let scheduler = dependencies.portability.scheduler
        backups = Task { await scheduler.run() }
    }

    /// With "On Quit" chosen, the snapshot is made before Chrono quits (spec data-portability D12). It never
    /// blocks quitting: a failure is logged inside and the app quits anyway.
    ///
    /// The work runs on its own thread while the main thread waits a little: `.terminateLater` would need the
    /// main actor, which AppKit does not run while it waits (checked in the running app: the reply never came).
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard case .ready(let dependencies) = startup else { return .terminateNow }
        let snapshot = dependencies.portability.quitSnapshot
        let finished = DispatchSemaphore(value: 0)
        Task.detached {
            await snapshot()
            finished.signal()
        }
        if finished.wait(timeout: .now() + Self.quitSnapshotLimit) == .timedOut {
            logger.error("The quit snapshot took too long; quitting without waiting")
        }
        return .terminateNow
    }

    /// Longest a quit waits for the "On Quit" snapshot.
    private static let quitSnapshotLimit: TimeInterval = 5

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
            logger.error("Checkpoint on quit failed: \(error, privacy: .private)")  // never blocks quitting
        }
    }

    private let logger = LogCategory.app.logger
}
