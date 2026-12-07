import XCTest

/// Launches Chrono the way every UI flow needs it: on the in-memory store, so no real data is touched; with the clock
/// starting at `clockStart`, so every run sees the same day and minute; on Live Tracker, whatever route an earlier run
/// saved; and ignoring saved window state, so a flow that ended with the window closed can't stop the next launch
/// from showing it.
enum AppLaunch {
    /// Wednesday 11 November 2026, 10:02 local time: a working day in every holiday region the fakes know, late
    /// enough that a seeded session starts today, and before the default workday ends, so the latest day that can
    /// take one is Tuesday.
    static let clockStart = "2026-11-11T10:02"

    @MainActor
    static func launch(_ extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ChronoInMemoryStore", "YES", "-ChronoClockStart", clockStart, "-shell.lastRoute", "tracker",
            "-ApplePersistenceIgnoreState", "YES",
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
