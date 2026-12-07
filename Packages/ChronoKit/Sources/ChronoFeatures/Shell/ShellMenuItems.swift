import ChronoCore
import ChronoDesign
import SwiftUI

/// A menu item for an action another module carries out. Disabled until that module registers a handler, and
/// always disabled with no model (failed startup).
struct ActionMenuItem: View {
    @Environment(\.openWindow) private var openWindow
    let model: RootViewModel?
    let action: ShellAction

    var body: some View {
        Button(model?.title(for: action) ?? action.title) {
            // What the action shows must be visible: bring back a closed window first.
            if action.showsWindow { openWindow(id: ShellCommands.mainWindowID) }
            model?.perform(action)
        }
        .keyboardShortcut(action.shortcut)
        .disabled(!(model?.isEnabled(action) ?? false))
        .accessibilityHint(action.accessibilityHint ?? "")
    }
}

/// A menu item that shows a route in the main window, opening the window first if it was closed. Like an action, it
/// does nothing while something holds the window, so leaving the screen can't drop an open sheet (spec app-shell
/// "Window holds").
struct RouteMenuItem: View {
    @Environment(\.openWindow) private var openWindow
    let model: RootViewModel?
    let route: ShellRoute
    let title: String

    var body: some View {
        Button(title) {
            guard let model, !model.isWindowHeld else { return }
            openWindow(id: ShellCommands.mainWindowID)  // shows a closed window, or brings an open one to the front
            model.select(route)
        }
        .keyboardShortcut(route.shortcut)
        .disabled(model == nil)
    }
}

/// View › Theme: the current theme is checked; choosing one applies and saves it.
struct ThemeMenuPicker: View {
    let model: RootViewModel?

    var body: some View {
        Picker(ShellStrings.themeMenu, selection: selection) {
            ForEach(AppearanceTheme.allCases, id: \.self) { id in
                Text(id.menuTitle).tag(id)
            }
        }
        .disabled(model == nil)
    }

    private var selection: Binding<AppearanceTheme> {
        Binding(
            get: { model?.theme ?? .obsidian },
            set: { id in
                guard let model else { return }
                Task { await model.choose(id) }
            }
        )
    }
}
