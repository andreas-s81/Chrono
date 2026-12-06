import ChronoCore
import ChronoDesign
import ChronoFeatures
import SwiftUI
import Testing

/// The route table from `spec/SPEC-app-shell.md` ("Routes", revision 2), checked row by row.
@Suite("ShellRoute")
struct ShellRouteTests {
    struct Row: Sendable, CustomTestStringConvertible {
        let route: ShellRoute
        let rawValue: String
        let group: SidebarGroup
        let sidebarTitle: String
        let screenTitle: String
        let symbol: String
        let keycap: String?

        var testDescription: String { rawValue }
    }

    static let spec: [Row] = [
        Row(
            route: .tracker, rawValue: "tracker", group: .workspace, sidebarTitle: "Timer",
            screenTitle: "Live Tracker", symbol: "timer", keycap: "⌘1"),
        Row(
            route: .timeline, rawValue: "timeline", group: .workspace, sidebarTitle: "Timeline",
            screenTitle: "Weekly Timeline", symbol: "calendar.day.timeline.left", keycap: "⌘2"),
        Row(
            route: .analytics, rawValue: "analytics", group: .workspace, sidebarTitle: "Analytics",
            screenTitle: "Analytics", symbol: "chart.line.uptrend.xyaxis", keycap: "⌘3"),
        Row(
            route: .tags, rawValue: "tags", group: .projects, sidebarTitle: "Projects & Tags",
            screenTitle: "Projects & Tags", symbol: "tag", keycap: "⌘4"),
        Row(
            route: .schedule, rawValue: "schedule", group: .preferences, sidebarTitle: "Settings",
            screenTitle: "Schedule & Workweek", symbol: "slider.horizontal.3", keycap: "⌘,"),
        Row(
            route: .appearance, rawValue: "appearance", group: .preferences, sidebarTitle: "Appearance",
            screenTitle: "Appearance", symbol: "paintpalette", keycap: nil),
        Row(
            route: .portability, rawValue: "portability", group: .preferences, sidebarTitle: "Backup & Export",
            screenTitle: "Backup & Export", symbol: "externaldrive", keycap: "⌘E"),
    ]

    @Test("Routes are declared in the spec's order")
    func order() {
        #expect(ShellRoute.allCases == Self.spec.map(\.route))
    }

    @Test("Each route matches its spec row", arguments: spec)
    func row(_ row: Row) {
        #expect(row.route.rawValue == row.rawValue)
        #expect(row.route.sidebarGroup == row.group)
        #expect(row.route.sidebarTitle == row.sidebarTitle)
        #expect(row.route.screenTitle == row.screenTitle)
        #expect(row.route.symbol == row.symbol)
        #expect(row.route.keycap == row.keycap)
        #expect(ShellRoute(rawValue: row.rawValue) == row.route)
    }

    @Test("Every route shortcut is Command plus one key")
    func shortcutsUseCommand() {
        for route in ShellRoute.allCases {
            guard let shortcut = route.shortcut else { continue }
            #expect(shortcut.modifiers == .command, "\(route.rawValue)")
        }
    }

    @Test("Across routes and actions, every shortcut has a modifier and none is used twice, ⌘T included")
    func shortcutsAreUniqueAndModified() {
        let shortcuts = ShellRoute.allCases.compactMap(\.shortcut) + ShellAction.allCases.compactMap(\.shortcut)
        for shortcut in shortcuts {
            #expect(!shortcut.modifiers.isEmpty, "\(ShortcutText.keycap(shortcut))")
        }
        let keycaps = shortcuts.map(ShortcutText.keycap)
        #expect(Set(keycaps).count == keycaps.count, "\(keycaps)")
        #expect(keycaps.contains("⌘T"))
    }

    @Test("Sidebar groups list their routes in order")
    func groups() {
        #expect(SidebarGroup.allCases == [.workspace, .projects, .preferences])
        #expect(SidebarGroup.workspace.title == "Workspace")
        #expect(SidebarGroup.projects.title == "Projects & Tags")
        #expect(SidebarGroup.preferences.title == "Preferences")
        #expect(SidebarGroup.workspace.routes == [.tracker, .timeline, .analytics])
        #expect(SidebarGroup.projects.routes == [.tags])
        #expect(SidebarGroup.preferences.routes == [.schedule, .appearance, .portability])
    }

    @Test("The screen identifier is the typed constant the UI tests use")
    func screenIdentifier() {
        #expect(ShellRoute.analytics.screenIdentifier == "screen.analytics")
    }

    @Test("The View menu lists every route but Schedule, which is the Settings item")
    func menuRoutes() {
        #expect(ShellRoute.menuRoutes == [.tracker, .timeline, .analytics, .tags, .appearance, .portability])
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

/// The theme names View › Theme and the Appearance screen list (spec "Menus and Commands").
@Suite("Theme names")
struct ThemeNameTests {
    @Test("Each theme has its full name")
    func names() {
        #expect(AppearanceTheme.obsidian.menuTitle == "Obsidian Chrono")
        #expect(AppearanceTheme.tokyoNight.menuTitle == "Tokyo Night Storm")
        #expect(AppearanceTheme.catppuccin.menuTitle == "Catppuccin Mocha")
    }

    @Test("The menu gives each theme its full name, in the order of AppearanceTheme")
    func menuTitles() {
        #expect(
            AppearanceTheme.allCases.map(\.menuTitle) == ["Obsidian Chrono", "Tokyo Night Storm", "Catppuccin Mocha"])
    }
}

/// The shell's typed identifiers (NFR MN4). The UI tests spell these strings, so they are pinned here.
@Suite("Shell identifiers")
struct ShellIdentifierTests {
    @Test("Accessibility identifiers keep the values the UI tests use")
    func accessibilityIDs() {
        #expect(ShellAccessibilityID.sidebarRow(.tags) == "sidebar.tags")
        #expect(ShellAccessibilityID.screen(.tracker) == "screen.tracker")
        #expect(ShellAccessibilityID.newTag == "sidebar.newTag")
        #expect(ShellAccessibilityID.search == "toolbar.search")
        #expect(ShellAccessibilityID.date == "toolbar.date")
        #expect(ShellAccessibilityID.themeCard(.tokyoNight) == "appearance.theme.tokyoNight")
        #expect(ShellAccessibilityID.startupError == "startup.error")
    }

    @Test("Stored keys keep their values, so remembered state survives the revision")
    func storedKeys() {
        #expect(DefaultsKey.lastRoute == "shell.lastRoute")
        #expect(SettingKey.appearanceTheme.rawValue == "appearance.theme")
    }

    @Test("Sidebar and window sizes match the spec")
    func layout() {
        #expect(SidebarLayout.minWidth == 200)
        #expect(SidebarLayout.idealWidth == 224)
        #expect(SidebarLayout.maxWidth == 280)
        #expect(SidebarLayout.appIconSize == 20)
        #expect(WindowLayout.minimumSize == CGSize(width: 900, height: 600))
    }
}
