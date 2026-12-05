import SwiftUI

/// Commands the shell shows in its menus but other modules carry out (spec "Action registry"). Until a module
/// registers a handler, the item is disabled.
public enum ShellAction: String, CaseIterable, Sendable {
    case newEntry, toggleTimer, commitTimer, focusTagInput, openCommandPalette

    /// The menu title when the handler gives none.
    public var title: String {
        switch self {
        case .newEntry: "New Log Entry…"
        case .toggleTimer: "Start Timer"
        case .commitTimer: "Stop & Commit"
        case .focusTagInput: "Add Tag…"
        case .openCommandPalette: "Command Palette…"
        }
    }

    /// Never a bare key: AppKit checks menu key equivalents before text fields, so Space as a key equivalent would
    /// stop Space from typing. `tracker` and `menu-bar` handle Space in their own views.
    public var shortcut: KeyboardShortcut? {
        switch self {
        case .newEntry: KeyboardShortcut("n")
        case .toggleTimer: nil
        case .commitTimer: KeyboardShortcut(.return, modifiers: .command)
        case .focusTagInput: KeyboardShortcut("t", modifiers: .option)
        case .openCommandPalette: KeyboardShortcut("k")
        }
    }

    /// Says how to trigger the action when the menu item has no key equivalent.
    public var accessibilityHint: String? {
        switch self {
        case .toggleTimer: "Space"
        case .newEntry, .commitTimer, .focusTagInput, .openCommandPalette: nil
        }
    }
}

/// How a module carries out a `ShellAction`. Registered on `RootViewModel`; registering again replaces it.
@MainActor
public struct ShellActionHandler {
    /// Replaces the menu title, such as "Pause" while recording.
    public var title: String?
    /// `false` keeps the menu item disabled, for example Stop & Commit with no running timer.
    public var isEnabled: Bool
    public var perform: () -> Void

    public init(title: String? = nil, isEnabled: Bool, perform: @escaping () -> Void) {
        self.title = title
        self.isEnabled = isEnabled
        self.perform = perform
    }
}
