import ChronoCore
import Foundation

@testable import ChronoFeatures

/// A `SettingsStore` that reads fine and fails every write.
struct ReadOnlySettingsStore: SettingsStore {
    struct Failure: Error, Equatable {}

    let base: InMemorySettingsStore

    func value<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey) async throws -> T? {
        try await base.value(type, for: key)
    }
    func setValue<T: Codable & Sendable>(_ value: T?, for key: SettingKey) async throws { throw Failure() }
    func observeValue<T: Codable & Sendable>(_ type: T.Type, for key: SettingKey) -> AsyncThrowingStream<T?, any Error>
    {
        base.observeValue(type, for: key)
    }
}

@MainActor
final class QuitCounter {
    var count = 0
}

/// Backup & Export on fakes: a manual clock, a recording alarm instead of real sleeping, an in-memory backup store.
@MainActor
struct PortabilityHarness {
    let memory: InMemoryStores
    let stores: Stores
    let backups: InMemoryBackupStore
    let time = ManualTimeSource(december(7, 9))
    let alarm = Alarm()
    let quits = QuitCounter()
    let scheduler: BackupScheduler
    let model: PortabilityViewModel

    init(
        stores override: Stores? = nil, snapshots: [Snapshot] = [], notice: RestoreNotice? = nil,
        failures: InMemoryBackupStore.Failures = .init()
    ) {
        let memory = InMemoryStores()
        self.memory = memory
        let stores = override ?? memory.stores
        self.stores = stores
        let backups = InMemoryBackupStore(snapshots: snapshots, failures: failures)
        self.backups = backups
        let alarm = self.alarm
        let quits = self.quits
        scheduler = BackupScheduler(
            store: backups, settings: stores.settings, time: time, calendar: scheduleCalendar,
            retryDelay: .minutes(15), sleep: alarm.sleep)
        model = PortabilityViewModel(
            stores: stores, backups: backups, scheduler: scheduler, time: time, calendar: scheduleCalendar,
            launchNotice: notice, quit: { quits.count += 1 })
    }

    static func snapshot(_ kind: SnapshotKind, _ date: Date) -> Snapshot {
        Snapshot(name: SnapshotName.make(kind: kind, at: date), date: date, kind: kind, byteCount: 1_000)
    }
}
