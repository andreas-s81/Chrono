/// Whether Chrono opens when you log in, as the system has it (spec menu-bar D18).
public enum LoginItemStatus: Sendable, Equatable {
    case enabled
    case disabled
    /// Registered, but waiting for you to allow it under Login Items in System Settings.
    case requiresApproval
    /// This copy of Chrono can't be a login item.
    case unavailable
}

/// Chrono's login item. The system is the source of truth, so nothing is stored: you can also remove Chrono under
/// System Settings › General › Login Items.
@MainActor
public protocol LoginItem: AnyObject {
    func status() -> LoginItemStatus
    /// Registers or unregisters Chrono; throws the system's reason when it refuses.
    func setEnabled(_ isEnabled: Bool) throws
    /// Opens System Settings at Login Items, where an approval is given.
    func openSystemSettings()
}
