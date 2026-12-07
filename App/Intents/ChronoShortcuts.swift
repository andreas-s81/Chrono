import AppIntents

/// Spotlight and Siri phrases (spec automation D8).
struct ChronoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartTimerIntent(), phrases: ["Start tracking in \(.applicationName)"],
            shortTitle: "Start Tracking",
            systemImageName: "play.fill")
        AppShortcut(
            intent: StopTimerIntent(), phrases: ["Stop tracking in \(.applicationName)"], shortTitle: "Stop Tracking",
            systemImageName: "stop.fill")
        AppShortcut(
            intent: PauseTimerIntent(), phrases: ["Pause \(.applicationName)"], shortTitle: "Pause Timer",
            systemImageName: "pause.fill")
    }
}
