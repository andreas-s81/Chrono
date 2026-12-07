import ChronoCore
import Foundation

extension DefaultTitle {
    /// The title used when the Schedule screen sets none (D24).
    public static var builtIn: String { ScheduleStrings.builtInDefaultTitle }

    static func resolve(_ typed: String, settings store: any SettingsStore) async -> String {
        await resolve(typed, settings: store, builtIn: builtIn)
    }
}
