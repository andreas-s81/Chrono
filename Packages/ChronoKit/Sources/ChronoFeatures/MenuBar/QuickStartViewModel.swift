import ChronoCore
import Foundation
import Observation

/// The global shortcut: loads, registers, changes and saves it (spec menu-bar D2, D3). One instance for the app's
/// lifetime, shared by the Settings card and the toolbar hint.
@MainActor
@Observable
public final class QuickStartViewModel {
    public private(set) var choice = HotKeyChoice.standard
    public private(set) var failure: String?

    private let settings: any SettingsStore
    private let registrar: any HotKeyRegistrar
    private let action: @MainActor () -> Void

    /// `action` is what the shortcut does: open or close the panel.
    public init(
        settings: any SettingsStore, registrar: any HotKeyRegistrar, action: @escaping @MainActor () -> Void
    ) {
        self.settings = settings
        self.registrar = registrar
        self.action = action
    }

    /// "⌥Space"; `nil` when the shortcut is off.
    public var keycap: String? { MenuBarStrings.keycap(choice) }

    /// Reads the saved choice and registers it. Missing or unreadable means ⌥Space; a bad value stays stored.
    public func load() async {
        do {
            choice = try await settings.value(HotKeyChoice.self, for: .menuBarHotKey) ?? .standard
        } catch {
            choice = .standard
            LogCategory.menuBar.logger.error("Reading the shortcut: \(String(describing: error), privacy: .private)")
        }
        register()
    }

    /// Applies and saves at once.
    public func choose(_ new: HotKeyChoice) async {
        guard new != choice else { return }
        choice = new
        register()
        do {
            try await settings.setValue(new, for: .menuBarHotKey)
        } catch {
            failure = MenuBarStrings.saveFailed(ErrorStrings.reason(error))
            LogCategory.menuBar.logger.error("Saving the shortcut: \(String(describing: error), privacy: .private)")
        }
    }

    private func register() {
        failure = registrar.register(choice, action: action) ? nil : MenuBarStrings.registrationFailed
    }
}
