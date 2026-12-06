import XCTest

/// Launches Chrono the way every UI flow needs it: on the in-memory store, so no real data is touched; on Live
/// Tracker, whatever route an earlier run saved; and ignoring saved window state, so a flow that ended with the
/// window closed can't stop the next launch from showing it.
enum AppLaunch {
    @MainActor
    static func launch(_ extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ChronoInMemoryStore", "YES", "-shell.lastRoute", "tracker", "-ApplePersistenceIgnoreState", "YES",
        ]
        app.launchArguments += extraArguments
        app.launch()
        return app
    }
}

extension XCUIApplication {
    /// The element with `identifier`, whatever its type.
    func element(_ identifier: String) -> XCUIElement {
        descendants(matching: .any)[identifier].firstMatch
    }
}
