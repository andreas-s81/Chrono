import ChronoFeatures
import SwiftUI

/// App entry point. Declares scenes and hands the dependencies built by `AppDelegate` to the views.
@main
struct ChronoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        AppAppearance.registerFonts()  // before the first window draws; logs "Fonts registered: N"
    }

    var body: some Scene {
        Window("Chrono", id: ShellCommands.mainWindowID) {
            switch appDelegate.startup {
            case .ready(let dependencies):
                RootView(model: dependencies.shell, content: ShellWiring.content(for: dependencies))
                    .modifier(IdlePromptAlert(model: dependencies.schedule.idlePrompt))
                    .modifier(TimerQuestionsAlert(model: dependencies.tracker.controls))
                    .environment(\.stores, dependencies.stores)
                    .environment(\.timeSource, dependencies.time)
            case .failed(let failure):
                StartupErrorView(failure: failure)
            }
        }
        // Open the window at every launch. SwiftUI otherwise remembers a window closed at quit and leaves it closed,
        // with no way back but the Window menu. The frame is still remembered (`NSWindow Frame main`).
        .defaultLaunchBehavior(.presented)
        .restorationBehavior(.disabled)
        .defaultSize(WindowLayout.defaultSize)
        .windowResizability(.contentMinSize)
        .commands { ShellCommands(model: appDelegate.startup.shell, opener: appDelegate.startup.opener) }
    }
}
