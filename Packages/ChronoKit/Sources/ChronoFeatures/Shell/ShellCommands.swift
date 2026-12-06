import SwiftUI

/// The shell's menu commands (spec "Menus and Commands"). They read the same `RootViewModel` as the window.
/// With no model, because startup failed, every Chrono command is disabled.
public struct ShellCommands: Commands {
    /// The main window's scene id. Route commands open it first, so they also work after it was closed.
    public static let mainWindowID = "main"

    @Environment(\.openWindow) private var openWindow
    private let model: RootViewModel?
    private let opener: MainWindowOpener?

    /// `opener` receives the `openWindow` action when the menus are built.
    public init(model: RootViewModel?, opener: MainWindowOpener? = nil) {
        self.model = model
        self.opener = opener
    }

    public var body: some Commands {
        // ⌘, opens Schedule & Workweek in the main window; there is no Settings window (resolved decision 1).
        CommandGroup(replacing: .appSettings) {
            routeButton(.schedule, title: ShellStrings.settingsMenu)
        }
        // File › New Log Entry… replaces New Window: there is one main window. New Tag… follows it.
        CommandGroup(replacing: .newItem) {
            actionButton(.newEntry)
            actionButton(.newTag)
        }
        // The View menu: every other route, above the system sidebar and full-screen items.
        CommandGroup(before: .sidebar) {
            ForEach(ShellRoute.menuRoutes) { route in
                routeButton(route, title: route.screenTitle)
            }
            Divider()
            actionButton(.openCommandPalette)
            ThemeMenuPicker(model: model)
            Divider()
        }
        CommandMenu(ShellStrings.timer) {
            actionButton(.toggleTimer)
            actionButton(.commitTimer)
            Divider()
            actionButton(.focusTagInput)
        }
        // Window › Chrono reopens or focuses the main window. SwiftUI lists no item for a single `Window` scene.
        // It stays enabled after a failed startup, because the window then shows why.
        CommandGroup(before: .windowList) {
            // Menu content is built at launch, which is the first moment the action is at hand.
            let _ = opener?.adopt(openWindow)
            Button(model?.title ?? ShellStrings.appName) { openWindow(id: Self.mainWindowID) }
        }
        // View › Show/Hide Sidebar (⌃⌘S), which SwiftUI leaves out unless asked.
        SidebarCommands()
        // No help book: the Help menu keeps only the system search field.
        CommandGroup(replacing: .help) {}
    }

    private func actionButton(_ action: ShellAction) -> some View {
        ActionMenuItem(model: model, action: action)
    }

    private func routeButton(_ route: ShellRoute, title: String) -> some View {
        RouteMenuItem(model: model, route: route, title: title)
    }
}

extension ShellRoute {
    /// The routes in the View menu, in order. Schedule & Workweek is the Chrono menu's Settings… item instead.
    public static var menuRoutes: [ShellRoute] { allCases.filter { $0 != .schedule } }
}
