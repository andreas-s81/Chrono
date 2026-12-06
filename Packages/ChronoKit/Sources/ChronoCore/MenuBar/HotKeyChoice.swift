/// The global shortcuts that open the menu-bar panel (spec menu-bar D2, D3). All use the space bar.
public enum HotKeyChoice: String, Codable, CaseIterable, Sendable {
    case optionSpace, optionShiftSpace, controlShiftSpace, controlOptionCommandSpace, off

    public static let standard = HotKeyChoice.optionSpace
}

/// Registers the one global shortcut with the system.
@MainActor
public protocol HotKeyRegistrar: AnyObject {
    /// Replaces any earlier registration; `.off` only removes it. Returns whether the system accepted it, which says
    /// nothing about another app using the same keys (D2).
    func register(_ choice: HotKeyChoice, action: @escaping @MainActor () -> Void) -> Bool
}
