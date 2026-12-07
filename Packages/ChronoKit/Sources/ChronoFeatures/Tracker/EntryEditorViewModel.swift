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
    /// How many committed entries the session would run over with the start as set; 0 for other modes (spec
    /// session-start-edit D7). Refreshed by `refreshOverlap()`.
    public var overlapCount: Int { overlapping.count }
    /// The entries themselves; empty for other modes.
    public private(set) var overlapping: [TimeEntry] = []
    /// The earliest of those entries, so the warning can say which one (and on which day) it means.
    public var overlapFirst: TimeEntry? { overlapping.min { $0.startedAt < $1.startedAt } }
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
        /// The session in progress as the caller sees it; an entry can't be saved over its span.
        var session: ActiveSession?
    }

    private let stores: Stores
    private let timer: TimerService
    private let time: any TimeSource
    /// The calendar of the date and time fields.
    let calendar: Calendar
    /// The session in progress, for the refusal to save over it; kept current by `refreshSession()`.
    private var runningSession: ActiveSession?

    init(mode: Mode, context: Context, prefill: EntryPrefill? = nil) {
        let (time, calendar) = (context.time, context.calendar)
        self.mode = mode
        stores = context.stores
        timer = context.timer
        self.time = time
        self.calendar = calendar
        runningSession = context.session
        switch mode {
        case .newEntry:
            let standard = ManualEntry.defaultSpan(
                at: time.now, beforeSessionStarting: context.session?.firstStartedAt, calendar: calendar)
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
        await refreshSession()
        do {
            tags = try await stores.tags.tags(includeArchived: true)
        } catch {
            saveFailure = TrackerStrings.tagsFailed(ErrorStrings.reason(error))
        }
    }

    /// Reads the session again: one may have started while the sheet was open.
    private func refreshSession() async {
        do {
            runningSession = try await stores.activeSession.load()
        } catch {
            // Best effort: a failed read keeps the session known so far, so the refusal still holds; Save reads again.
            LogCategory.tracker.logger.error(
                "Reading the session failed: \(String(describing: error), privacy: .private)")
        }
    }

    // MARK: What is shown

    /// The end can be edited on entries only: a session ends when it is logged. Its start can be (spec
    /// session-start-edit D6).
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
            guard let working = try? workingSession() else { return nil }  // try? best effort: `problem` says why
            return TimerRules.activeDuration(of: working, at: time.now)
        }
    }

    /// The first thing that keeps Save disabled.
    public var problem: String? {
        do {
            switch mode {
            case .newEntry, .entry: _ = try editedEntry()
            case .session: _ = try workingSession()
            }
            return nil
        } catch {
            return TrackerStrings.problem(error)
        }
    }

    public var canSave: Bool { problem == nil && !isSaving }

    /// The session as Save would leave it: the pauses as edited, then the start moved (clipping the pauses it
    /// leaves outside), all checked once (spec session-start-edit D4).
    private func workingSession() throws -> ActiveSession {
        guard case .session(let session) = mode else { throw TimerError.noActiveSession }
        let widest = min(startedAt, session.firstStartedAt)
        // Pauses must lie inside the span, which for a running session ends now.
        _ = try ActiveSession(
            title: title, firstStartedAt: widest, pauses: pauses,
            pausedSince: session.pausedSince ?? max(time.now, widest)
        ).validated()
        let edited = ActiveSession(
            title: title, firstStartedAt: widest, pauses: pauses, pausedSince: session.pausedSince)
        return try TimerRules.movingStart(of: edited, to: startedAt, at: time.now)
    }

    /// Counts the committed entries the session would overlap, from the start as set until the end of its span.
    public func refreshOverlap() async {
        guard case .session(let session) = mode else { return }
        let end = session.pausedSince ?? max(time.now, startedAt)
        guard end > startedAt else {
            overlapping = []
            return
        }
        let found = try? await stores.entries.entries(overlapping: DateInterval(start: startedAt, end: end))
        overlapping = found ?? []  // best effort: the warning is advice, Save doesn't depend on it
    }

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
        // Claimed before the first suspension: a second Save that starts while the session is re-read would pass
        // the same check, and the entry would be stored twice.
        guard !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }
        await refreshSession()
        guard problem == nil else { return false }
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
        // An entry that already lay over the session may be edited otherwise; moving it there isn't allowed.
        let moved = startedAt != original.startedAt || endedAt != original.endedAt
        if moved, ManualEntry.runsOver(runningSession, startedAt: startedAt, endedAt: endedAt, at: time.now) {
            throw ManualEntryProblem.overRunningSession
        }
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
        if let problem = ManualEntry.problem(
            startedAt: startedAt, endedAt: endedAt, pauses: pauses, at: time.now, runningSession: runningSession)
        {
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
                .map { DateInterval(start: $0.startedAt, end: max($0.startedAt, $0.endedAt)) },
            startedAt: startedAt == session.firstStartedAt ? nil : startedAt)
    }
}
