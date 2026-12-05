import ChronoDesign
import SwiftUI

/// The shell's menu commands (spec "Menus and Commands"). They read the same `RootViewModel` as the window.
/// With no model, because startup failed, every Chrono command is disabled.
public struct ShellCommands: Commands {
    /// The main window's scene id. Route commands open it first, so they also work after it was closed.
    public static let mainWindowID = "main"

    @Environment(\.openWindow) private var openWindow
    private let model: RootViewModel?

    public init(model: RootViewModel?) {
        self.model = model
    }

    public var body: some Commands {
        // ⌘, opens Schedule & Workweek in the main window; there is no Settings window (resolved decision 1).
        CommandGroup(replacing: .appSettings) {
            routeButton(.schedule, title: "Settings…")
        }
        // File › New Log Entry… replaces New Window: there is one main window.
        CommandGroup(replacing: .newItem) {
            actionButton(.newEntry)
        }
        // The View menu: every other route, above the system sidebar and full-screen items.
        CommandGroup(before: .sidebar) {
            ForEach(ShellRoute.menuRoutes) { route in
                routeButton(route, title: route.title)
            }
            Divider()
            actionButton(.openCommandPalette)
            Picker("Theme", selection: themeSelection) {
                ForEach(ThemeID.allCases, id: \.self) { id in
                    Text(id.menuTitle).tag(id)
                }
            }
            .disabled(model == nil)
            Divider()
        }
        CommandMenu("Timer") {
            actionButton(.toggleTimer)
            actionButton(.commitTimer)
            Divider()
            actionButton(.focusTagInput)
        }
        // Window › Chrono reopens or focuses the main window. SwiftUI lists no item for a single `Window` scene.
        // It stays enabled after a failed startup, because the window then shows why.
        CommandGroup(before: .windowList) {
            Button(model?.title ?? "Chrono") { openWindow(id: Self.mainWindowID) }
        }
        // View › Show/Hide Sidebar (⌃⌘S), which SwiftUI leaves out unless asked.
        SidebarCommands()
        // No help book: the Help menu keeps only the system search field.
        CommandGroup(replacing: .help) {}
    }

    /// The current theme, checked in View › Theme. Choosing one applies and saves it.
    private var themeSelection: Binding<ThemeID> {
        Binding(
            get: { model?.theme.id ?? .obsidian },
            set: { id in
                guard let model else { return }
                Task { await model.choose(id) }
            }
        )
    }

    /// A menu item for an action another module carries out. Disabled until that module registers a handler.
    private func actionButton(_ action: ShellAction) -> some View {
        Button(model?.title(for: action) ?? action.title) { model?.perform(action) }
            .keyboardShortcut(action.shortcut)
            .disabled(!(model?.isEnabled(action) ?? false))
            .accessibilityHint(action.accessibilityHint ?? "")
    }

    private func routeButton(_ route: ShellRoute, title: String) -> some View {
        Button(title) {
            guard let model else { return }
            openWindow(id: Self.mainWindowID)  // shows a closed window, or brings an open one to the front
            model.select(route)
        }
        .keyboardShortcut(route.shortcut)
        .disabled(model == nil)
    }
}

extension ShellRoute {
    /// The routes in the View menu, in order. Schedule & Workweek is the Chrono menu's Settings… item instead.
    public static var menuRoutes: [ShellRoute] { allCases.filter { $0 != .schedule } }
}
