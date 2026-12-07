/// A `LoginItem` that registers nothing: an in-memory launch and the tests use it, so no real login item is made.
public final class FakeLoginItem: LoginItem {
    /// What `status()` reports; switching sets it, and a test sets it to stand in for System Settings.
    public var current: LoginItemStatus
    /// What the next `setEnabled` throws.
    public var failure: (any Error)?
    public private(set) var openedSystemSettings = 0

    public init(status: LoginItemStatus = .disabled) {
        current = status
    }

    public func status() -> LoginItemStatus { current }

    public func setEnabled(_ isEnabled: Bool) throws {
        if let failure { throw failure }
        current = isEnabled ? .enabled : .disabled
    }

    public func openSystemSettings() {
        openedSystemSettings += 1
    }
}
