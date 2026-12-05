import ChronoCore
import ChronoFeatures
import SwiftUI

/// App entry point. Builds the dependency graph and declares scenes; no feature logic lives here.
@main
struct ChronoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    /// Read by `persistence` to choose between the on-disk and in-memory store.
    private let configuration = AppConfiguration(arguments: ProcessInfo.processInfo.arguments)

    var body: some Scene {
        Window("Chrono", id: "main") {
            RootView(model: RootViewModel())
        }
    }
}
