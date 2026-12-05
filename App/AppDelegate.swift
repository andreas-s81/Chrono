import AppKit

/// AppKit lifecycle hooks. `menu-bar` attaches the status item here and `persistence` adds the
/// WAL checkpoint on termination.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {}
