import ChronoCore
import Foundation

/// The title a new entry or session gets when none was typed (spec schedule D24): the one set on the Schedule
/// screen, else "Work". Editing an existing entry never uses it.
enum DefaultTitle {
    static func resolve(_ typed: String, settings store: any SettingsStore) async -> String {
        guard isBlank(typed) else { return typed }
        let configured = await ScheduleRepository.load(from: store).settings.defaultTitle
        return isBlank(configured) ? ScheduleStrings.builtInDefaultTitle : configured
    }

    private static func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
