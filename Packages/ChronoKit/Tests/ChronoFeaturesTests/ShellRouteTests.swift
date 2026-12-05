import ChronoDesign
import ChronoFeatures
import SwiftUI
import Testing

/// The route table from `spec/SPEC-app-shell.md` ("Routes"), checked row by row.
@Suite("ShellRoute")
struct ShellRouteTests {
    struct Row: Sendable, CustomTestStringConvertible {
        let route: ShellRoute
        let rawValue: String
        let section: ShellSection
        let title: String
        let symbol: String
        let keycap: String?

        var testDescription: String { rawValue }
    }

    static let spec: [Row] = [
        Row(
            route: .tracker, rawValue: "tracker", section: .workspace, title: "Live Tracker", symbol: "stopwatch",
            keycap: "⌘1"),
        Row(
            route: .timeline, rawValue: "timeline", section: .workspace, title: "Weekly Timeline", symbol: "calendar",
            keycap: "⌘2"),
        Row(
            route: .analytics, rawValue: "analytics", section: .workspace, title: "Analytics", symbol: "chart.bar",
            keycap: "⌘3"),
        Row(route: .tags, rawValue: "tags", section: .workspace, title: "Projects & Tags", symbol: "tag", keycap: "⌘4"),
        Row(
            route: .schedule, rawValue: "schedule", section: .system, title: "Schedule & Workweek", symbol: "clock",
            keycap: "⌘,"),
        Row(
            route: .portability, rawValue: "portability", section: .system, title: "Backup & Export",
            symbol: "square.and.arrow.up", keycap: "⌘E"),
    ]

    @Test("Routes are declared in the spec's order")
    func order() {
        #expect(ShellRoute.allCases == Self.spec.map(\.route))
    }

    @Test("Each route matches its spec row", arguments: spec)
    func row(_ row: Row) {
        #expect(row.route.rawValue == row.rawValue)
        #expect(row.route.section == row.section)
        #expect(row.route.title == row.title)
        #expect(row.route.symbol == row.symbol)
        #expect(row.route.keycap == row.keycap)
        #expect(ShellRoute(rawValue: row.rawValue) == row.route)
    }

    @Test("Every shortcut is Command plus one key")
    func shortcutsUseCommand() {
        for route in ShellRoute.allCases {
            guard let shortcut = route.shortcut else { continue }
            #expect(shortcut.modifiers == .command, "\(route.rawValue)")
        }
    }

    @Test("Across routes, actions and Settings, every shortcut has a modifier and none is used twice")
    func shortcutsAreUniqueAndModified() {
        let shortcuts = ShellRoute.allCases.compactMap(\.shortcut) + ShellAction.allCases.compactMap(\.shortcut)
        for shortcut in shortcuts {
            #expect(!shortcut.modifiers.isEmpty, "\(ShortcutText.keycap(shortcut))")
        }
        let keycaps = shortcuts.map(ShortcutText.keycap)
        #expect(Set(keycaps).count == keycaps.count, "\(keycaps)")
    }

    @Test("Sections list their routes in order")
    func sections() {
        #expect(ShellSection.allCases == [.workspace, .system])
        #expect(ShellSection.workspace.title == "Workspace")
        #expect(ShellSection.system.title == "System")
        #expect(ShellSection.workspace.routes == [.tracker, .timeline, .analytics, .tags])
        #expect(ShellSection.system.routes == [.schedule, .portability])
    }

    @Test("The View menu lists every route but Schedule, which is the Settings item")
    func menuRoutes() {
        #expect(ShellRoute.menuRoutes == [.tracker, .timeline, .analytics, .tags, .portability])
    }

    @Test("Keycap text spells modifiers first and the key in upper case")
    func keycapText() {
        #expect(ShortcutText.keycap(KeyboardShortcut("k")) == "⌘K")
        #expect(ShortcutText.keycap(KeyboardShortcut(.return, modifiers: .command)) == "⌘⏎")
        #expect(ShortcutText.keycap(KeyboardShortcut("t", modifiers: .option)) == "⌥T")
        #expect(
            ShortcutText.keycap(KeyboardShortcut("s", modifiers: [.command, .control, .shift, .option])) == "⌃⌥⇧⌘S")
        #expect(ShortcutText.keycap(KeyboardShortcut(.space, modifiers: .option)) == "⌥Space")
    }

    @Test("The accessibility hint speaks the shortcut")
    @MainActor
    func accessibilityHint() {
        #expect(ShellRoute.tracker.accessibilityHint == "Command 1")
        #expect(ShellRoute.schedule.accessibilityHint == "Command Comma")
        #expect(ShellRoute.tags.accessibilityHint == "Command 4")
    }
}

/// The theme names the toolbar badge and View › Theme show (spec "Toolbar", "Menus and Commands").
@Suite("Theme names")
struct ThemeNameTests {
    @Test("The badge names the active theme")
    func badgeTitles() {
        #expect(ThemeID.obsidian.badgeTitle == "Obsidian")
        #expect(ThemeID.tokyoNight.badgeTitle == "Tokyo Night Storm")
    }

    @Test("The menu gives each theme its full name, in the order of ThemeID")
    func menuTitles() {
        #expect(ThemeID.allCases.map(\.menuTitle) == ["Obsidian Chrono", "Tokyo Night Storm"])
    }
}
