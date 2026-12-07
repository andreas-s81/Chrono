import ChronoCore
import Foundation
import Observation
import os

/// State for the main window and its menus: the selected route and the theme. One instance per app, shared by
/// `RootView` and the menu commands so they always agree.
@MainActor
@Observable
public final class RootViewModel {
    /// The `UserDefaults` key holding the last route's raw value (declared in `DefaultsKey`).
    public static let lastRouteKey = DefaultsKey.lastRoute
    /// Where the chosen `AppearanceTheme` is stored (declared on `SettingKey`).
    public static let themeKey = SettingKey.appearanceTheme

    /// The app's name: the window title and Window › Chrono.
    public let title = ShellStrings.appName
    /// The chosen theme; the views draw its `ChronoTheme`. Obsidian until `load()` reads the stored choice.
    public private(set) var theme: AppearanceTheme = .obsidian
    /// Why the last theme choice couldn't be saved, shown as an alert until dismissed.
    public private(set) var saveError: String?
    /// The screen the window shows. Starts on the last route, or Live Tracker.
    public private(set) var selectedRoute: ShellRoute
    /// One handler per action, from the module that owns it. Observed, so menus update as soon as it changes.
    private var handlers: [ShellAction: ShellActionHandler] = [:]
    /// What can hold the main window: a module's sheet or palette, any sheet or alert on a window.
    @ObservationIgnored private var holds: [@MainActor () -> Bool] = []

    @ObservationIgnored private let settings: any SettingsStore
    /// Window and UI state only (persistence boundary). Scene storage isn't used: macOS turns scene restoration
    /// off while "Close windows when quitting an application" is on, which is the default.
    @ObservationIgnored private let defaults: UserDefaults
    /// Set once the user picks a theme, so a slow `load()` can't undo the choice.
    @ObservationIgnored private var hasChosenTheme = false
    @ObservationIgnored private let logger = LogCategory.shell.logger

    public init(settings: any SettingsStore, defaults: UserDefaults) {
        self.settings = settings
        self.defaults = defaults
        selectedRoute = defaults.string(forKey: Self.lastRouteKey).flatMap(ShellRoute.init(rawValue:)) ?? .tracker
    }

    /// Shows `route` in the main window and remembers it for the next launch.
    public func select(_ route: ShellRoute) {
        selectedRoute = route
        defaults.set(route.rawValue, forKey: Self.lastRouteKey)
    }

    /// Applies the stored theme. A missing value keeps Obsidian. An unreadable one also keeps Obsidian, is logged,
    /// and stays stored as it is until the user picks a theme.
    public func load() async {
        do {
            let stored = try await settings.value(AppearanceTheme.self, for: Self.themeKey)
            if let stored, !hasChosenTheme {
                theme = stored
            }
        } catch {
            logger.error(
                "Couldn't read the stored theme, using Obsidian: \(String(describing: error), privacy: .private)")
        }
    }

    /// Applies `choice` at once, then saves it. If saving fails, the theme stays for this session and `saveError`
    /// says why.
    public func choose(_ choice: AppearanceTheme) async {
        hasChosenTheme = true
        theme = choice
        do {
            try await settings.setValue(choice, for: Self.themeKey)
        } catch {
            logger.error("Couldn't save the theme: \(String(describing: error), privacy: .private)")
            saveError = ErrorStrings.reason(error)
        }
    }

    /// Clears `saveError` once the alert is dismissed.
    public func dismissSaveError() {
        saveError = nil
    }

    // MARK: Actions

    /// Lets the module that owns `action` carry it out. Replaces any earlier handler.
    public func register(_ handler: ShellActionHandler, for action: ShellAction) {
        handlers[action] = handler
    }

    /// Disables `action` again, for example when its screen goes away.
    public func unregister(_ action: ShellAction) {
        handlers[action] = nil
    }

    /// The registered handler, or `nil` while no module handles `action`.
    public func handler(for action: ShellAction) -> ShellActionHandler? {
        handlers[action]
    }

    /// Whether `action`'s menu item and buttons are enabled.
    public func isEnabled(_ action: ShellAction) -> Bool {
        handlers[action]?.isEnabled ?? false
    }

    /// The menu title: the handler's, or the default.
    public func title(for action: ShellAction) -> String {
        handlers[action]?.title ?? action.title
    }

    /// Adds something that, while it returns `true`, holds the main window: an action that would show something
    /// there (`ShellAction.showsWindow`) then does nothing, so it can't interrupt a sheet or throw away what was
    /// typed in it (spec timeline D21, command-palette D1).
    public func addWindowHold(_ isHolding: @escaping @MainActor () -> Bool) {
        holds.append(isHolding)
    }

    /// Whether anything holds the main window now.
    public var isWindowHeld: Bool { holds.contains { $0() } }

    /// Runs `action` if it is enabled and, when it would show something in the window, nothing holds the window;
    /// otherwise does nothing.
    public func perform(_ action: ShellAction) {
        guard let handler = handlers[action], handler.isEnabled else { return }
        guard !(action.showsWindow && isWindowHeld) else { return }
        handler.perform()
    }
}
