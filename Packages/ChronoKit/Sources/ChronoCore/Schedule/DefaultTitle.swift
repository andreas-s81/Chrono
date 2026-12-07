import Foundation

/// The title a new entry or session gets when none was given (spec schedule D24): the one set on the Schedule
/// screen, else `builtIn` ("Work", from the app's String Catalog). Editing an existing entry never uses it.
public enum DefaultTitle {
    public static func resolve(_ typed: String, settings store: any SettingsStore, builtIn: String) async -> String {
        guard isBlank(typed) else { return typed }
        let configured = await ScheduleRepository.load(from: store).settings.defaultTitle
        return isBlank(configured) ? builtIn : configured
    }

    private static func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
