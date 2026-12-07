import Foundation

/// The saved schedule as read: what to use, and whether the stored value had to be ignored.
public struct LoadedSchedule: Sendable, Equatable {
    public let settings: ScheduleSettings
    /// The stored value couldn't be read or broke a rule; the defaults are used and the stored value is kept.
    public let isUnreadable: Bool

    public init(settings: ScheduleSettings, isUnreadable: Bool = false) {
        self.settings = settings
        self.isUnreadable = isUnreadable
    }

    static let unreadable = LoadedSchedule(settings: ScheduleDefaults.settings, isUnreadable: true)
}

/// Reads and writes the one stored `ScheduleSettings`, the same way for every consumer (spec schedule D1).
public enum ScheduleRepository {
    public static func load(from store: any SettingsStore) async -> LoadedSchedule {
        do {
            let stored = try await store.value(StoredSchedule.self, for: .schedule)
            return loaded(stored)
        } catch {
            LogCategory.schedule.logger.error(
                "Reading the schedule failed: \(String(describing: error), privacy: .private)")
            return .unreadable
        }
    }

    /// The saved schedule now, then after every change. A failed read yields `.unreadable` and the observation
    /// starts again after `Resubscription.retryDelay`, so a follower that lives until quit isn't left on old settings.
    public static func observe(
        _ store: any SettingsStore, sleep: @escaping Resubscription.Sleep = Resubscription.systemSleep
    ) -> AsyncStream<LoadedSchedule> {
        let first = store.observeValue(StoredSchedule.self, for: .schedule)
        return AsyncStream { continuation in
            let task = Task {
                await Resubscription.follow(
                    { store.observeValue(StoredSchedule.self, for: .schedule) }, first: first, sleep: sleep,
                    failed: { error in
                        LogCategory.schedule.logger.error(
                            "Observing the schedule failed: \(String(describing: error), privacy: .private)")
                        continuation.yield(.unreadable)
                    },
                    apply: { continuation.yield(loaded($0)) })
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Validates and writes the settings in one write.
    public static func save(_ settings: ScheduleSettings, to store: any SettingsStore) async throws {
        let valid = try settings.validated()
        try await store.setValue(valid, for: .schedule)
        LogCategory.schedule.logger.notice("Saved the schedule")
    }

    private static func loaded(_ stored: StoredSchedule?) -> LoadedSchedule {
        guard let stored else { return LoadedSchedule(settings: ScheduleDefaults.settings) }
        guard let settings = stored.settings, settings.isValid else {
            LogCategory.schedule.logger.error("The stored schedule is unusable; using the defaults")
            return .unreadable
        }
        return LoadedSchedule(settings: settings)
    }
}

/// Reads any JSON object without failing, so an observation outlives a stored value this version can't read.
private struct StoredSchedule: Codable, Sendable {
    let settings: ScheduleSettings?

    init(from decoder: any Decoder) throws {
        // try? best effort: a value this version can't read is reported as `nil`, never thrown.
        settings = try? ScheduleSettings(from: decoder)
    }

    func encode(to encoder: any Encoder) throws {
        try settings?.encode(to: encoder)
    }
}
