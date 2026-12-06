import ChronoCore
import Foundation
import Observation

/// Makes the automatic snapshots (spec data-portability D3, D4, D14). Runs for the app's lifetime, independent
/// of whether the screen is open. It sleeps until the next snapshot is due, never on a repeating timer, and
/// sleeps for nothing at all with "On Quit".
@MainActor
@Observable
public final class BackupScheduler {
    public typealias Sleep = @Sendable (Duration) async throws -> Void

    /// Goes up whenever the scheduler changes the folder, so the screen reloads its history.
    public private(set) var revision = 0
    public private(set) var failure: String?

    private let store: any BackupStore
    private let settings: any SettingsStore
    private let time: any TimeSource
    private let calendar: Calendar
    private let sleep: Sleep
    private let retryDelay: Duration

    public init(
        store: any BackupStore, settings: any SettingsStore, time: any TimeSource, calendar: Calendar,
        retryDelay: Duration = .minutes(15), sleep: @escaping Sleep = { try await Task.sleep(for: $0) }
    ) {
        self.store = store
        self.settings = settings
        self.time = time
        self.calendar = calendar
        self.retryDelay = retryDelay
        self.sleep = sleep
    }

    /// Follows the stored policy until cancelled. A change of policy starts over under the new one.
    public func run() async {
        var cycle: Task<Void, Never>?
        defer { cycle?.cancel() }
        do {
            for try await stored in settings.observeValue(BackupPolicy.self, for: .backupPolicy) {
                cycle?.cancel()
                let policy = stored ?? .standard
                cycle = Task { await follow(policy) }
            }
        } catch {
            LogCategory.persistence.logger.error(
                "Reading the backup policy: \(String(describing: error), privacy: .public)")
            cycle?.cancel()
            cycle = Task { await follow(.standard) }
            await cycle?.value
        }
    }

    /// With "On Quit" chosen, makes the snapshot as Chrono quits. Never throws and never blocks quitting.
    public func snapshotOnQuit() async {
        await Self.quitSnapshot(store: store, settings: settings, time: time)
    }

    /// The quit snapshot without the main actor, so it can run on its own thread while the main thread waits:
    /// AppKit doesn't run main-actor work while it waits to terminate (checked in the running app).
    public nonisolated static func quitSnapshot(
        store: any BackupStore, settings: any SettingsStore, time: any TimeSource
    ) async {
        let policy: BackupPolicy
        do {
            policy = try await settings.value(BackupPolicy.self, for: .backupPolicy) ?? .standard
        } catch {
            policy = .standard
        }
        guard policy.frequency == .onQuit else { return }
        do {
            try await store.create(kind: policy.frequency.kind, at: time.now)
            try await store.prune(policy: policy, now: time.now)
        } catch {
            LogCategory.persistence.logger.error(
                "Quit snapshot failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// Prunes once for the policy, then makes a snapshot whenever one is due and sleeps to the next due time.
    private func follow(_ policy: BackupPolicy) async {
        await prune(policy)
        while !Task.isCancelled {
            do {
                let existing = try await store.snapshots()
                let now = time.now
                guard
                    let due = BackupSchedule.nextDue(
                        policy.frequency, snapshots: existing, now: now, calendar: calendar)
                else { return }
                if due <= now {
                    try await store.create(kind: policy.frequency.kind, at: now)
                    failure = nil
                    revision += 1
                    await prune(policy)
                } else {
                    try await sleep(.seconds(due.timeIntervalSince(now)))
                }
            } catch is CancellationError {
                return
            } catch {
                failure = PortabilityStrings.backupFailed(PortabilityStrings.describe(error))
                LogCategory.persistence.logger.error(
                    "Backup failed: \(String(describing: error), privacy: .public)")
                // best-effort: a cancelled retry sleep ends the loop through the check above
                try? await sleep(retryDelay)
            }
        }
    }

    private func prune(_ policy: BackupPolicy) async {
        do {
            let removed = try await store.prune(policy: policy, now: time.now)
            if !removed.isEmpty { revision += 1 }
        } catch {
            failure = PortabilityStrings.pruneFailed(PortabilityStrings.describe(error))
        }
    }
}
