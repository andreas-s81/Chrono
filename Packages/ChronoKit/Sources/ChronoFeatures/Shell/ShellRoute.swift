import ChronoDesign
import SwiftUI

/// The main window's screens. This is the one table that the sidebar, the menus, the shortcut keycaps and the
/// tests all read (spec "Routes"). Raw values are stored as the last route, so they never change.
public enum ShellRoute: String, CaseIterable, Codable, Sendable, Identifiable {
    case tracker, timeline, analytics, tags, schedule, portability

    public var id: Self { self }

    public var title: String {
        switch self {
        case .tracker: "Live Tracker"
        case .timeline: "Weekly Timeline"
        case .analytics: "Analytics"
        case .tags: "Projects & Tags"
        case .schedule: "Schedule & Workweek"
        case .portability: "Backup & Export"
        }
    }

    /// The SF Symbol shown in the sidebar and on the placeholder screen.
    public var symbol: String {
        switch self {
        case .tracker: "stopwatch"
        case .timeline: "calendar"
        case .analytics: "chart.bar"
        case .tags: "tag"
        case .schedule: "clock"
        case .portability: "square.and.arrow.up"
        }
    }

    public var section: ShellSection {
        switch self {
        case .tracker, .timeline, .analytics, .tags: .workspace
        case .schedule, .portability: .system
        }
    }

    /// Every route has one today; optional so a later route can go without. Menus and sidebar keycaps read this.
    /// ⌘4 for Projects & Tags departs from the design's map (spec resolved decision 5).
    public var shortcut: KeyboardShortcut? {
        switch self {
        case .tracker: KeyboardShortcut("1")
        case .timeline: KeyboardShortcut("2")
        case .analytics: KeyboardShortcut("3")
        case .tags: KeyboardShortcut("4")
        case .schedule: KeyboardShortcut(",")
        case .portability: KeyboardShortcut("e")
        }
    }

    /// The shortcut as a keycap shows it, such as `⌘1`.
    public var keycap: String? { shortcut.map(ShortcutText.keycap) }

    /// The shortcut spelled out for VoiceOver, such as "Command 1".
    @MainActor public var accessibilityHint: String? { keycap.map { Keycap($0).accessibilityText } }

    /// The identifier of the route's screen, kept when a module replaces the placeholder.
    public var screenIdentifier: String { "screen.\(rawValue)" }
}

/// The sidebar's groups of routes, in display order.
public enum ShellSection: String, CaseIterable, Sendable {
    case workspace, system

    /// Shown upper-cased as the overline.
    public var title: String {
        switch self {
        case .workspace: "Workspace"
        case .system: "System"
        }
    }

    public var routes: [ShellRoute] { ShellRoute.allCases.filter { $0.section == self } }
}

/// Turns a `KeyboardShortcut` into the text a `Keycap` shows.
public enum ShortcutText {
    /// Modifiers in the macOS menu order (⌃⌥⇧⌘), then the key upper-cased, such as `⌘E` or `⌥Space`.
    public static func keycap(_ shortcut: KeyboardShortcut) -> String {
        let modifiers: [(EventModifiers, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        let prefix = modifiers.filter { shortcut.modifiers.contains($0.0) }.map(\.1).joined()
        return prefix + key(shortcut.key)
    }

    private static func key(_ key: KeyEquivalent) -> String {
        switch key {
        case .return: "⏎"
        case .space: "Space"
        case .escape: "⎋"
        case .tab: "⇥"
        case .delete: "⌫"
        default: String(key.character).uppercased()
        }
    }
}
