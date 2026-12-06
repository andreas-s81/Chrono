import ChronoCore
import Foundation
import Observation

/// What a new entry starts with when something other than the defaults asks for it (spec timeline D8, D11).
public struct EntryPrefill: Sendable, Equatable {
    public var span: DateInterval
    public var title: String
    public var tagIDs: [ChronoCore.Tag.ID]
    public var notes: String

    public init(span: DateInterval, title: String = "", tagIDs: [ChronoCore.Tag.ID] = [], notes: String = "") {
        self.span = span
        self.title = title
        self.tagIDs = tagIDs
        self.notes = notes
    }
}

/// The editor for a new manual entry, a committed entry or the current session (spec tracker D14, D15, D19). It
/// holds a working copy; nothing changes before Save. Pause and time rules are `PauseEditing`'s.
@MainActor
@Observable
public final class EntryEditorViewModel: Identifiable {
    public enum Mode: Sendable, Equatable {
        case newEntry
        case entry(TimeEntry)
        case session(ActiveSession)
    }

    public nonisolated let id = UUID()
    public let mode: Mode
    public var title: String
    public var notes: String
    public private(set) var tagIDs: [Tag.ID]
    public var startedAt: Date
    public var endedAt: Date
    public var pauses: [Pause]
    /// Every tag, so archived ones already on the entry still have a name.
    public private(set) var tags: [Tag] = []
    /// Why the last Save didn't happen.
    public private(set) var saveFailure: String?
    /// A Save is under way; a second one would insert the new entry twice.
    public private(set) var isSaving = false
    /// The entry Delete was pressed for. The screen asks for confirmation once the sheet has gone.
    public private(set) var deletionRequested: TimeEntry?

    /// Only a committed entry can be deleted from here.
    public var canDelete: Bool {
        if case .entry = mode { true } else { false }
    }

    public func requestDelete() {
        if case .entry(let entry) = mode { deletionRequested = entry }
    }

    /// What every editor works with.
    struct Context {
        let stores: Stores
        let timer: TimerService
        let time: any TimeSource
        let calendar: Calendar
    }

    private let stores: Stores
    private let timer: TimerService
    private let time: any TimeSource

    init(mode: Mode, context: Context, prefill: EntryPrefill? = nil) {
        let (time, calendar) = (context.time, context.calendar)
        self.mode = mode
        stores = context.stores
        timer = context.timer
        self.time = time
        switch mode {
        case .newEntry:
            let standard = ManualEntry.defaultSpan(at: time.now, calendar: calendar)
            let given =
                prefill ?? EntryPrefill(span: DateInterval(start: standard.start, end: standard.end))
            (title, notes, tagIDs, pauses) = (given.title, given.notes, given.tagIDs, [])
            (startedAt, endedAt) = (given.span.start, given.span.end)
        case .entry(let entry):
            (title, notes, tagIDs, pauses) = (entry.title, entry.notes ?? "", entry.tagIDs, entry.pauses)
            (startedAt, endedAt) = (entry.startedAt, entry.endedAt)
        case .session(let session):
            (title, notes) = (session.title, session.notes ?? "")
            (tagIDs, pauses) = (session.tagIDs, session.pauses)
            (startedAt, endedAt) = (session.firstStartedAt, session.pausedSince ?? time.now)
        }
    }

    public func load() async {
        do {
            tags = try await stores.tags.tags(includeArchived: true)
        } catch {
            saveFailure = TrackerStrings.tagsFailed(ErrorStrings.reason(error))
        }
    }

    // MARK: What is shown

    /// The start and end of the current session can't be edited (timer-core deferred).
    public var canEditTimes: Bool {
        if case .session = mode { false } else { true }
    }

    /// Unarchived tags, and any already chosen.
    public var offeredTags: [Tag] {
        tags.filter { !$0.isArchived || tagIDs.contains($0.id) }
    }

    /// What Save would store as active time; `nil` while something is wrong.
    public var activeDuration: Duration? {
        switch mode {
        case .newEntry, .entry:
            return (try? editedEntry())?.activeDuration  // try? best effort: `problem` says what is wrong
        case .session:
            guard problem == nil else { return nil }
            return .between(startedAt, endedAt) - pauses.totalDuration
        }
    }

    /// The first thing that keeps Save disabled.
    public var problem: String? {
        do {
            switch mode {
            case .newEntry, .entry: _ = try editedEntry()
            case .session(let session):
                _ = try ActiveSession(
                    title: title, firstStartedAt: session.firstStartedAt, pauses: pauses,
                    pausedSince: session.pausedSince ?? max(time.now, session.firstStartedAt)
                ).validated()
            }
            return nil
        } catch {
            return TrackerStrings.problem(error)
        }
    }

    public var canSave: Bool { problem == nil && !isSaving }

    // MARK: Edits

    public func toggleTag(_ id: Tag.ID) {
        if let index = tagIDs.firstIndex(of: id) {
            tagIDs.remove(at: index)
        } else {
            tagIDs.append(id)
        }
    }

    /// A 5 minute pause after the last one, or in the middle of the entry.
    public func addPause() {
        let step = Duration.minutes(TrackerLimits.manualEntryStepMinutes) / .seconds(1)
        let end = canEditTimes ? endedAt : time.now
        let middle = startedAt.addingTimeInterval(end.timeIntervalSince(startedAt) / 2)
        let free = pauses.map(\.endedAt).max() ?? middle
        let start = free.addingTimeInterval(step) <= end ? free : middle
        pauses.append(Pause(startedAt: start, endedAt: start.addingTimeInterval(step), kind: .manual))
        pauses.sort { $0.startedAt < $1.startedAt }
    }

    public func removePause(_ id: Pause.ID) {
        pauses.removeAll { $0.id == id }
    }

    // MARK: Saving

    /// Returns whether the sheet can close.
    public func save() async -> Bool {
        guard canSave else { return false }
        isSaving = true
        defer { isSaving = false }
        do {
            switch mode {
            case .newEntry:
                let resolved = await DefaultTitle.resolve(title, settings: stores.settings)
                Self.log(try await stores.entries.insertMakingRoom(try newEntry(titled: resolved)))
            case .entry: Self.log(try await stores.entries.updateMakingRoom(try editedEntry()))
            case .session(let session): _ = try await timer.apply(edit(of: session))
            }
            return true
        } catch TimerError.sessionChanged {
            saveFailure = TrackerStrings.sessionEnded
        } catch {
            saveFailure = TrackerStrings.saveFailed(ErrorStrings.reason(error))
            LogCategory.tracker.logger.error("Saving an edit failed: \(String(describing: error), privacy: .private)")
        }
        return false
    }

    /// Saving cut back, split or deleted other entries to make room (timeline D7).
    private static func log(_ plan: EntryTrimPlan) {
        guard !plan.isEmpty else { return }
        LogCategory.tracker.logger.notice(
            "Made room: \(plan.updates.count, privacy: .public) trimmed, \(plan.inserts.count, privacy: .public) split, \(plan.deletes.count, privacy: .public) removed"
        )
    }

    private var storedNotes: String? {
        notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes
    }

    private func editedEntry() throws -> TimeEntry {
        guard case .entry(let original) = mode else { return try newEntry(titled: title) }
        guard endedAt <= time.now || endedAt == original.endedAt else { throw ManualEntryProblem.inFuture }
        var edited = original
        // Only re-time when the times changed: a v1 entry or a lunch deduction keeps its active time otherwise.
        if startedAt != original.startedAt || endedAt != original.endedAt {
            edited = try PauseEditing.retiming(original, startedAt: startedAt, endedAt: endedAt)
        }
        edited = try applyingPauseEdits(to: edited, original: original)
        edited.title = title
        edited.tagIDs = tagIDs
        edited.notes = storedNotes
        return try edited.validated()
    }

    private func newEntry(titled title: String) throws -> TimeEntry {
        if let problem = ManualEntry.problem(startedAt: startedAt, endedAt: endedAt, pauses: pauses, at: time.now) {
            throw problem
        }
        return try ManualEntry.entry(
            title: title, startedAt: startedAt, endedAt: endedAt, tagIDs: tagIDs, notes: storedNotes, pauses: pauses
        ).validated()
    }

    /// Removes, moves and adds pauses on `entry` so that they match the working copy, checked once at the end.
    private func applyingPauseEdits(to entry: TimeEntry, original: TimeEntry) throws -> TimeEntry {
        let removed = entry.pauses.map(\.id).filter { id in !pauses.contains { $0.id == id } }
        // A pause the user didn't touch stays as re-timing left it: clipped or gone.
        let touched = pauses.filter { !original.pauses.contains($0) }
        let changed = touched.filter { pause in entry.pauses.contains { $0.id == pause.id } }
        let added = touched.filter { pause in !entry.pauses.contains { $0.id == pause.id } }
            .map { DateInterval(start: $0.startedAt, end: max($0.startedAt, $0.endedAt)) }
        return try PauseEditing.applying(removed: removed, changed: changed, added: added, to: entry)
    }

    private func edit(of session: ActiveSession) -> SessionEdit {
        let before = session.pauses
        return SessionEdit(
            session: session.firstStartedAt, draft: SessionDraft(title: title, tagIDs: tagIDs, notes: storedNotes),
            removedPauses: before.map(\.id).filter { id in !pauses.contains { $0.id == id } },
            changedPauses: pauses.filter { pause in before.contains { $0.id == pause.id && $0 != pause } },
            addedPauses: pauses.filter { pause in !before.contains { $0.id == pause.id } }
                .map { DateInterval(start: $0.startedAt, end: max($0.startedAt, $0.endedAt)) })
    }
}
