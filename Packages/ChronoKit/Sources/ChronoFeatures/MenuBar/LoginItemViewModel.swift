import ChronoCore
import Foundation
import Observation

/// Launch at Login on the System & Shortcuts card (spec menu-bar D18): shows what the system says, read again when
/// the card appears and when Chrono becomes active, and switches it.
@MainActor
@Observable
public final class LoginItemViewModel {
    public private(set) var status = LoginItemStatus.disabled
    /// Why the last switch failed; cleared by the next one.
    public private(set) var failure: String?

    private let item: any LoginItem

    public init(item: any LoginItem) {
        self.item = item
        refresh()
    }

    /// The switch reads on while the system has Chrono, approved or not.
    public var isOn: Bool { status == .enabled || status == .requiresApproval }

    public var needsApproval: Bool { status == .requiresApproval }

    public var isAvailable: Bool { status != .unavailable }

    public func refresh() {
        status = item.status()
    }

    /// Registers or unregisters Chrono; on failure says why. Either way the switch then shows the real status.
    public func setEnabled(_ isEnabled: Bool) {
        do {
            try item.setEnabled(isEnabled)
            failure = nil
            LogCategory.menuBar.logger.notice("Launch at login \(isEnabled ? "on" : "off", privacy: .public)")
        } catch {
            failure = MenuBarStrings.loginItemFailed(ErrorStrings.reason(error))
            LogCategory.menuBar.logger.error("Launch at login: \(String(describing: error), privacy: .private)")
        }
        refresh()
    }

    public func openSystemSettings() {
        item.openSystemSettings()
    }
}
