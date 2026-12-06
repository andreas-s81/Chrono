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
    /// How many operations are under way: one finishing doesn't clear the busy state another still needs.
    private var workCount = 0
    public var isWorking: Bool { workCount > 0 }
    public private(set) var restore: RestoreRequest?
    /// The export dialog's choices.
    public var options = ExportOptions()
    /// The range picker and the custom dates; `options.range` follows them (D7).
    public var rangeChoice = ExportRangeChoice.allTime {
        didSet { applyRange() }
    }
    public var customFrom: Date {
        didSet { applyRange() }
    }
    public var customTo: Date {
        didSet { applyRange() }
    }

    public let scheduler: BackupScheduler
    private let stores: Stores
    private let backups: any BackupStore
    private let time: any TimeSource
    let calendar: Calendar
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
        (customFrom, customTo) = Self.defaultCustomSpan(now: time.now, calendar: calendar)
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
            // The scheduler falls back to the standard policy too, so the screen shows what runs (AR9).
            policy = .standard
            failure = PortabilityStrings.settingsReadFailed(ErrorStrings.reason(error))
        }
        await reload()
    }

    public func reload() async {
        do {
            snapshots = try await backups.snapshots()
        } catch {
            failure = PortabilityStrings.historyFailed(ErrorStrings.reason(error))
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
        let previous = policy
        policy = edited
        do {
            try await stores.settings.setValue(edited, for: .backupPolicy)
            failure = nil
        } catch {
            // The stored policy, and so the scheduler, didn't change: show that one again.
            policy = previous
            failure = PortabilityStrings.settingsFailed(ErrorStrings.reason(error))
        }
    }

    // MARK: Snapshots

    /// Makes a verified manual snapshot now.
    public func runBackupNow() async {
        workCount += 1
        defer { workCount -= 1 }
        do {
            try await backups.create(kind: .manual, at: time.now)
            failure = nil
        } catch {
            failure = PortabilityStrings.backupFailed(ErrorStrings.reason(error))
        }
        await reload()
    }

    public func delete(_ snapshot: Snapshot) async {
        do {
            try await backups.delete(snapshot)
            failure = nil
        } catch {
            failure = PortabilityStrings.deleteFailed(ErrorStrings.reason(error))
        }
        await reload()
    }

    /// The bytes of a snapshot, for "Save a Copy…".
    public func copy(of snapshot: Snapshot) async -> Data? {
        do {
            return try await backups.contents(of: snapshot)
        } catch {
            failure = PortabilityStrings.copyFailed(ErrorStrings.reason(error))
            return nil
        }
    }

    /// Clears the message shown, whether it was this screen's or the scheduler's.
    public func dismissFailure() {
        failure = nil
        scheduler.dismissFailure()
    }

    /// The save panel's outcome for an export or a copy. A failure shows; cancelling the panel is not one (AR9).
    public func saveFinished(_ result: Result<URL, any Error>) {
        guard case .failure(let error) = result, (error as? CocoaError)?.code != .userCancelled else { return }
        failure = PortabilityStrings.saveFailed(ErrorStrings.reason(error))
    }

    // MARK: Restore (D6)

    /// Verifies the source and asks for confirmation. Nothing is staged and nothing changes yet.
    public func beginRestore(_ source: RestoreSource) async {
        // One restore at a time: the alert must describe the file that is staged.
        guard !isWorking, restore == nil else { return }
        workCount += 1
        defer { workCount -= 1 }
        do {
            let check = try await backups.prepareRestore(source)
            // best-effort: if the session can't be read the alert simply doesn't name it
            let running = (try? await stores.activeSession.load()) != nil
            restore = RestoreRequest(
                source: source, entryCount: check.entryCount, replacesRunningSession: running,
                restoresSession: check.hasSession)
            failure = nil
        } catch {
            failure = PortabilityStrings.restoreRefused(ErrorStrings.reason(error))
        }
    }

    /// "Quit and Restore": makes the "Before restore" snapshot, stages the file and quits. If any step fails
    /// nothing is staged and Chrono keeps running.
    public func confirmRestore() async {
        guard restore != nil, !isConfirming else { return }
        // The alert goes away at once, and a late Cancel can't undo what is being staged.
        restore = nil
        isConfirming = true
        workCount += 1
        defer { workCount -= 1 }
        do {
            try await backups.commitRestore(at: time.now)
            quit()
        } catch {
            failure = PortabilityStrings.restoreFailed(ErrorStrings.reason(error))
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
        workCount += 1
        defer { workCount -= 1 }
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
            let daysOff = try await markedDays(in: options.range, today: today)
            let input = ExportInput(
                entries: entries, tags: tags, daysOff: daysOff, range: interval, exportedAt: time.now,
                calendar: calendar)
            failure = nil
            return ExportFile(
                data: await Self.encode(input, options: options), fileName: name, format: options.format)
        } catch {
            failure = PortabilityStrings.exportFailed(ErrorStrings.reason(error))
            return nil
        }
    }

    /// The markers whose own day lies in `range` (spec data-portability D7). Only read when the export carries them.
    private func markedDays(in range: ExportRange, today: DayKey) async throws -> [DayOff] {
        guard options.includeDaysOff else { return [] }
        let days = range.dayRange(today: today) ?? (Self.firstDay, Self.lastDay)
        let marked = try await stores.daysOff.daysOff(in: days.first...days.last)
        return marked.map { DayOff(day: $0.key, kind: $0.value) }
    }

    private static let firstDay = DayKey(year: 1, month: 1, day: 1)
    private static let lastDay = DayKey(year: 9_999, month: 12, day: 31)

    /// Encodes away from the main actor: a large export takes a noticeable moment (spec data-portability criterion 8).
    @concurrent
    private nonisolated static func encode(_ input: ExportInput, options: ExportOptions) async -> Data {
        Data(ExportEncoder.text(input, options: options).utf8)
    }
}
