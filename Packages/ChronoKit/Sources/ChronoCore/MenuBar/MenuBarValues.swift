extension SettingKey {
    /// The chosen `HotKeyChoice` (spec menu-bar "Setting").
    public static let menuBarHotKey = SettingKey("menubar.hotkey")
}

/// When the menu-bar clock next changes (spec menu-bar D5).
public enum StatusClock {
    /// How long until `active`, shown in whole seconds floored, reads one second more.
    public static func untilNextSecond(active: Duration) -> Duration {
        .seconds(1) - .nanoseconds(active.components.attoseconds / 1_000_000_000)
    }
}
