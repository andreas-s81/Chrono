import Foundation

/// How long a UI flow waits for the app to catch up. The hosted CI runner is a slow virtual machine, so it passes
/// `TEST_RUNNER_CHRONO_UI_WAIT_SCALE` (xcodebuild hands it to the test runner without the prefix) to stretch every
/// wait; a Mac runs them as written.
enum Wait {
    private static let scale =
        ProcessInfo.processInfo.environment["CHRONO_UI_WAIT_SCALE"].flatMap(TimeInterval.init) ?? 1

    /// An ordinary reaction: a screen switch, a sheet, a row appearing.
    static let short: TimeInterval = 5 * scale
    /// An app launch or a first screen.
    static let long: TimeInterval = 10 * scale
}
