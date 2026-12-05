import ChronoFeatures
import SwiftUI

/// App entry point. Declares scenes and hands the dependencies built by `AppDelegate` to the views.
@main
struct ChronoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Chrono", id: "main") {
            switch appDelegate.startup {
            case .ready(let dependencies):
                RootView(model: RootViewModel())
                    .environment(\.stores, dependencies.stores)
            case .failed(let failure):
                StartupErrorView(failure: failure)
            }
        }
    }
}
