import ChronoDesign
import SwiftUI

/// The main window's screens. This is the one table that the sidebar, the menus, the shortcut keycaps and the
/// tests all read (spec "Routes"). Raw values are stored as the last route, so they never change.
public enum ShellRoute: String, CaseIterable, Codable, Sendable, Identifiable {
    case tracker, timeline, analytics, tags, schedule, appearance, portability

    public var id: Self { self }

    /// The short label the sidebar shows, as in the design.
    public var sidebarTitle: String {
        switch self {
        case .tracker: ShellStrings.timer
        case .timeline: ShellStrings.timeline
        case .analytics: ShellStrings.analytics
        case .tags: ShellStrings.projectsAndTags
        case .schedule: ShellStrings.settings
        case .appearance: ShellStrings.appearance
        case .portability: ShellStrings.backupAndExport
        }
    }

    /// The full name: placeholder screens, the View menu and VoiceOver.
    public var screenTitle: String {
        switch self {
        case .tracker: ShellStrings.liveTracker
        case .timeline: ShellStrings.weeklyTimeline
        case .analytics: ShellStrings.analytics
        case .tags: ShellStrings.projectsAndTags
        case .schedule: ShellStrings.scheduleAndWorkweek
        case .appearance: ShellStrings.appearance
        case .portability: ShellStrings.backupAndExport
        }
    }

    /// The SF Symbol shown in the sidebar and on the placeholder screen.
    public var symbol: String { ShellSymbol.route(self) }

    public var sidebarGroup: SidebarGroup {
        switch self {
        case .tracker, .timeline, .analytics: .workspace
        case .tags: .projects
        case .schedule, .appearance, .portability: .preferences
        }
    }

    /// Every route has one but Appearance; optional so a route can go without. Menus and sidebar keycaps read this.
    /// ⌘4 for Projects & Tags departs from the design's map (spec resolved decision 5).
    public var shortcut: KeyboardShortcut? {
        switch self {
        case .tracker: KeyboardShortcut("1")
        case .timeline: KeyboardShortcut("2")
        case .analytics: KeyboardShortcut("3")
        case .tags: KeyboardShortcut("4")
        case .schedule: KeyboardShortcut(",")
        case .appearance: nil
        case .portability: KeyboardShortcut("e")
        }
    }

    /// The shortcut as a keycap shows it, such as `⌘1`.
    public var keycap: String? { shortcut.map(ShortcutText.keycap) }

    /// The shortcut spelled out for VoiceOver, such as "Command 1".
    @MainActor public var accessibilityHint: String? { keycap.map { Keycap($0).accessibilityText } }

    /// The identifier of the route's screen, kept when a module replaces the placeholder.
    public var screenIdentifier: String { ShellAccessibilityID.screen(self) }
}

/// The sidebar's groups, top to bottom (spec "Sidebar"). Projects & Tags is a group whose header is the tags route.
public enum SidebarGroup: String, CaseIterable, Sendable {
    case workspace, projects, preferences

    /// Shown upper-cased as the overline.
    public var title: String {
        switch self {
        case .workspace: ShellStrings.workspace
        case .projects: ShellStrings.projectsAndTags
        case .preferences: ShellStrings.preferences
        }
    }

    public var routes: [ShellRoute] { ShellRoute.allCases.filter { $0.sidebarGroup == self } }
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
        case .space: ShellStrings.spaceKey
        case .escape: "⎋"
        case .tab: "⇥"
        case .delete: "⌫"
        default: String(key.character).uppercased()
        }
    }
}
