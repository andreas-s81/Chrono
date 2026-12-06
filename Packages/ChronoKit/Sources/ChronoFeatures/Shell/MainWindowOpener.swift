import SwiftUI

/// Lets code outside the SwiftUI scenes, such as the menu-bar panel, bring up the main window, also after it was
/// closed (spec menu-bar D13). `ShellCommands`, which exist whether or not a window does, hand over the same
/// `openWindow` action Window › Chrono uses.
@MainActor
public final class MainWindowOpener {
    private var action: OpenWindowAction?

    public init() {}

    public var isReady: Bool { action != nil }

    func adopt(_ action: OpenWindowAction) {
        self.action = action
    }

    /// Shows a closed window, or brings an open one to the front.
    public func open() {
        action?(id: ShellCommands.mainWindowID)
    }
}
