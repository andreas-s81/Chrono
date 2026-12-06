import ChronoCore
import Foundation
import Observation

/// What a confirmed restore will replace, shown before anything is staged (spec data-portability D6).
public struct RestoreRequest: Sendable, Equatable {
    public let source: RestoreSource
    public let entryCount: Int
    /// The data being restored replaces a running session as well.
    public let replacesRunningSession: Bool
    /// The backup holds a timer; once restored it runs again from when it started.
    public let restoresSession: Bool
}

/// A finished export, ready for the save panel.
public struct ExportFile: Sendable, Equatable {
    public let data: Data
    public let fileName: String
    public let format: ExportFormat
}

/// What happened to a restore that was staged before this launch.
public enum RestoreNotice: Sendable, Equatable {
    case restored
    case failed(String)
}

/// Backup & Export: the policy, the snapshots, run now, restore and exports (spec data-portability).
@MainActor
@Observable
public final class PortabilityViewModel {
    public private(set) var policy = BackupPolicy.standard
    public private(set) var snapshots: [Snapshot] = []
    public private(set) var failure: String?
    public private(set) var isWorking = false
    public private(set) var restore: RestoreRequest?
    /// The export dialog's choices.
    public var options = ExportOptions()

    public let scheduler: BackupScheduler
    private let stores: Stores
    private let backups: any BackupStore
    private let time: any TimeSource
    private let calendar: Calendar
    private let quit: @MainActor () -> Void
    private let launchNotice: RestoreNotice?
    private var isConfirming = false

    public init(
        stores: Stores, backups: any BackupStore, scheduler: BackupScheduler, time: any TimeSource,
        calendar: Calendar, launchNotice: RestoreNotice? = nil, quit: @escaping @MainActor () -> Void
    ) {
        self.stores = stores
        self.backups = backups
        self.scheduler = scheduler
        self.time = time
        self.calendar = calendar
        self.launchNotice = launchNotice
        self.quit = quit
    }

    /// The moment the screen works from.
    public var now: Date { time.now }

    public var totalBytes: Int64 { snapshots.reduce(0) { $0 + $1.byteCount } }

    /// The message about a restore applied at launch, or `nil`.
    public var notice: String? {
        switch launchNotice {
        case .restored: PortabilityStrings.noticeRestored
        case .failed(let reason): PortabilityStrings.noticeRestoreFailed(reason)
        case nil: nil
        }
    }

    /// The message to show: this screen's own failure first, then the scheduler's.
    public var shownFailure: String? { failure ?? scheduler.failure }

    /// Reads the policy and the history.
    public func load() async {
        do {
            policy = try await stores.settings.value(BackupPolicy.self, for: .backupPolicy) ?? .standard
        } catch {
            policy = .standard
        }
        await reload()
    }

    public func reload() async {
        do {
            snapshots = try await backups.snapshots()
        } catch {
            failure = PortabilityStrings.historyFailed(PortabilityStrings.describe(error))
        }
    }

    // MARK: Policy

    public func choose(frequency: BackupFrequency) async { await change { $0.frequency = frequency } }
    public func choose(keepLast: Int?) async { await change { $0.keepLast = keepLast } }
    public func choose(pruneOlderThanDays: Bool) async { await change { $0.pruneOlderThanDays = pruneOlderThanDays } }

    /// Saves at once. The scheduler follows the stored value and prunes under the new one.
    private func change(_ edit: (inout BackupPolicy) -> Void) async {
        var edited = policy
        edit(&edited)
        guard edited != policy else { return }
        policy = edited
        do {
            try await stores.settings.setValue(edited, for: .backupPolicy)
            failure = nil
        } catch {
            failure = PortabilityStrings.settingsFailed(PortabilityStrings.describe(error))
        }
    }

    // MARK: Snapshots

    /// Makes a verified manual snapshot now.
    public func runBackupNow() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await backups.create(kind: .manual, at: time.now)
            failure = nil
        } catch {
            failure = PortabilityStrings.backupFailed(PortabilityStrings.describe(error))
        }
        await reload()
    }

    public func delete(_ snapshot: Snapshot) async {
        do {
            try await backups.delete(snapshot)
            failure = nil
        } catch {
            failure = PortabilityStrings.deleteFailed(PortabilityStrings.describe(error))
        }
        await reload()
    }

    /// The bytes of a snapshot, for "Save a Copy…".
    public func copy(of snapshot: Snapshot) async -> Data? {
        do {
            return try await backups.contents(of: snapshot)
        } catch {
            failure = PortabilityStrings.copyFailed(PortabilityStrings.describe(error))
            return nil
        }
    }

    public func dismissFailure() { failure = nil }

    // MARK: Restore (D6)

    /// Verifies the source and asks for confirmation. Nothing is staged and nothing changes yet.
    public func beginRestore(_ source: RestoreSource) async {
        isWorking = true
        defer { isWorking = false }
        do {
            let check = try await backups.prepareRestore(source)
            // best-effort: if the session can't be read the alert simply doesn't name it
            let running = (try? await stores.activeSession.load()) != nil
            restore = RestoreRequest(
                source: source, entryCount: check.entryCount, replacesRunningSession: running,
                restoresSession: check.hasSession)
            failure = nil
        } catch {
            failure = PortabilityStrings.restoreRefused(PortabilityStrings.describe(error))
        }
    }

    /// "Quit and Restore": makes the "Before restore" snapshot, stages the file and quits. If any step fails
    /// nothing is staged and Chrono keeps running.
    public func confirmRestore() async {
        guard restore != nil, !isConfirming else { return }
        // The alert goes away at once, and a late Cancel can't undo what is being staged.
        restore = nil
        isConfirming = true
        isWorking = true
        defer { isWorking = false }
        do {
            try await backups.commitRestore(at: time.now)
            quit()
        } catch {
            failure = PortabilityStrings.restoreFailed(PortabilityStrings.describe(error))
            isConfirming = false
            await cancelRestore()
        }
    }

    public func cancelRestore() async {
        guard !isConfirming else { return }
        restore = nil
        try? await backups.cancelRestore()  // best-effort: a leftover candidate is replaced by the next restore
        await reload()
    }

    // MARK: Export (D7)

    /// Builds the export for the current options.
    public func makeExport() async -> ExportFile? {
        isWorking = true
        defer { isWorking = false }
        let today = DayKey(time.now, calendar: calendar)
        let name = options.fileName(today: today)
        do {
            if options.format == .sqlite {
                return ExportFile(data: try await backups.databaseCopy(), fileName: name, format: .sqlite)
            }
            let interval = options.range.interval(today: today, calendar: calendar)
            let window = interval ?? DateInterval(start: .distantPast, end: .distantFuture)
            let entries = try await stores.entries.entries(overlapping: window)
                .filter { entry in interval.map { EntryRules.startsIn(entry, $0) } ?? true }
            let tags = try await stores.tags.tags(includeArchived: true)
            let input = ExportInput(
                entries: entries, tags: tags, range: interval, exportedAt: time.now, calendar: calendar)
            failure = nil
            return ExportFile(
                data: Data(ExportEncoder.text(input, options: options).utf8), fileName: name, format: options.format)
        } catch {
            failure = PortabilityStrings.exportFailed(PortabilityStrings.describe(error))
            return nil
        }
    }
}
