import ChronoCore
import Foundation
import Observation

/// What the timer is doing, for buttons, menu titles and the sidebar dot.
public enum TimerState: Sendable, Equatable {
    case idle, running, paused
}

/// The app's timer commands and the work item (spec tracker D5, D8, D19). One instance for the app's lifetime: the
/// tracker screen, the menu commands, the question alerts and the sidebar dot share it. Every change goes through
/// `TimerService`.
@MainActor
@Observable
public final class TimerControlsViewModel {
    public private(set) var session: ActiveSession?
    /// Every tag, archived ones too, in sidebar order.
    public private(set) var tags: [Tag] = []
    /// What the work-item field shows: the session's title, or the draft while idle.
    public private(set) var title = ""
    private var idleTagIDs: [Tag.ID] = []
    /// The lunch, too-short or discard question waiting for an answer.
    public internal(set) var question: TimerQuestion?
    /// The committed entries the session overlaps (see `refreshOverlap()`).
    public private(set) var overlapping: [TimeEntry] = []
    public var overlapCount: Int { overlapping.count }
    /// The earliest of those entries, so the warning can say which one (and on which day) it means.
    public var overlapFirst: TimeEntry? { overlapping.min { $0.startedAt < $1.startedAt } }
    /// The entry the last Log Entry made, until it is dismissed or a new session starts. The tracker uses it to say
    /// where an entry went that doesn't start today (tracker D1), since today's log can't show it.
    public internal(set) var lastLogged: TimeEntry?
    /// A command that failed, shown as an alert.
    public var failure: String?
    /// Called when the timer starts, pauses, resumes or stops, so menu items can follow.
    public var onStateChange: ((TimerState) -> Void)?

    let stores: Stores
    let timer: TimerService
    let time: any TimeSource
    /// Places a lunch deduction (spec schedule D9).
    let calendar: Calendar
    /// Typed since the field last matched the session.
    private var isTitleDirty = false
    private var reportedState: TimerState?

    private let sleep: Resubscription.Sleep

    public init(
        stores: Stores, timer: TimerService, time: any TimeSource, calendar: Calendar,
        sleep: @escaping Resubscription.Sleep = Resubscription.systemSleep
    ) {
        self.sleep = sleep
        self.stores = stores
        self.timer = timer
        self.time = time
        self.calendar = calendar
    }

    // MARK: What is shown

    /// A session is running, so time-based figures move.
    public var isRunning: Bool { session?.isRunning ?? false }

    public var state: TimerState {
        guard let session else { return .idle }
        return session.isRunning ? .running : .paused
    }

    /// The tags of the session, or of the draft while idle.
    public var chosenTagIDs: [Tag.ID] { session?.tagIDs ?? idleTagIDs }

    public func activeDuration(at now: Date) -> Duration {
        session.map { TimerRules.activeDuration(of: $0, at: now) } ?? .zero
    }

    /// "Now" for views that redraw on a `TimelineView` tick.
    public var now: Date { time.now }

    // MARK: Following the stores

    /// Runs until cancelled; started once by the composition root. A failed observation is reported and started again.
    public func run() async {
        async let sessions: Void = followSession()
        async let catalog: Void = followTags()
        _ = await (sessions, catalog)
    }

    private func followSession() async {
        await Resubscription.follow(
            { stores.activeSession.observe() }, sleep: sleep, failed: report, apply: { apply($0) })
    }

    private func followTags() async {
        await Resubscription.follow(
            { stores.tags.observeTags(includeArchived: true) }, sleep: sleep, failed: report, apply: { tags = $0 })
    }

    /// Takes over a new session value, keeping text typed for the same session.
    func apply(_ new: ActiveSession?) {
        let isSame = new?.firstStartedAt == session?.firstStartedAt
        // A session that ended takes its title and tags with it; the idle draft starts empty again.
        if !isSame {
            isTitleDirty = false
            title = new?.title ?? ""
            idleTagIDs = []
            if new != nil { lastLogged = nil }
        } else if let new, !isTitleDirty {
            title = new.title
        }
        session = new
        if let question, question.session != new?.firstStartedAt { self.question = nil }
        if state != reportedState {
            reportedState = state
            onStateChange?(state)
        }
    }

    // MARK: The work item

    public func setTitle(_ text: String) {
        let cut = String(text.prefix(TimeEntry.maximumTitleLength))
        guard cut != title else { return }
        title = cut
        isTitleDirty = true
    }

    /// Return in the field: start when idle, otherwise save the title.
    public func submitTitle() async {
        if session == nil { await start() } else { await flushTitle() }
    }

    /// Saves a typed title to the session it was typed for (D5, D19). Called on focus loss and before commands.
    public func flushTitle() async {
        guard isTitleDirty, let session else { return }
        let draft = SessionDraft(title: title, tagIDs: session.tagIDs, notes: session.notes)
        isTitleDirty = false
        await perform { try await timer.updateDraft(draft, expecting: session.firstStartedAt) }
    }

    public func toggleTag(_ id: Tag.ID) async {
        var chosen = chosenTagIDs
        if let index = chosen.firstIndex(of: id) {
            chosen.remove(at: index)
        } else {
            chosen.append(id)
        }
        guard let session else {
            idleTagIDs = chosen
            return
        }
        let draft = SessionDraft(title: title, tagIDs: chosen, notes: session.notes)
        isTitleDirty = false
        await perform { try await timer.updateDraft(draft, expecting: session.firstStartedAt) }
    }

    // MARK: Commands

    public func start() async {
        guard session == nil else { return }
        let typed = title
        isTitleDirty = false
        let resolved = await DefaultTitle.resolve(typed, settings: stores.settings)
        guard session == nil else { return }
        let draft = SessionDraft(title: resolved, tagIDs: idleTagIDs)
        await perform { try await timer.start(draft) }
    }

    /// Space and the main button: start, pause or resume.
    public func toggle() async {
        guard session != nil else { return await start() }
        await flushTitle()
        await perform { try await timer.toggle() }
    }

    /// Moves the session's start `delta` earlier (negative) or later; the nudge in the hero (spec session-start-edit
    /// D5). The typed title is saved first: the session is named by its start, so it is a new session to the screen.
    public func moveStart(by delta: Duration) async {
        guard let session, let start = movedStart(of: session, by: delta) else { return }
        await flushTitle()
        await perform { try await timer.moveStart(to: start, expecting: session.firstStartedAt) }
    }

    /// Whether the nudge would be accepted: not after now, nor after the open pause (D1).
    public func canMoveStart(by delta: Duration) -> Bool {
        session.flatMap { movedStart(of: $0, by: delta) } != nil
    }

    private func movedStart(of session: ActiveSession, by delta: Duration) -> Date? {
        let start = session.firstStartedAt.addingTimeInterval(delta / .seconds(1))
        return (try? TimerRules.movingStart(of: session, to: start, at: time.now)) == nil ? nil : start
    }

    /// Counts the committed entries the session now overlaps, which its commit will cut or remove (timeline D7).
    public func refreshOverlap() async {
        let end = session.map { $0.pausedSince ?? max(time.now, $0.firstStartedAt) }
        guard let session, let end, end > session.firstStartedAt else {
            overlapping = []
            return
        }
        let found = try? await stores.entries.entries(
            overlapping: DateInterval(start: session.firstStartedAt, end: end))
        overlapping = found ?? []  // best effort: it is a warning, nothing depends on it
    }

    /// Continues a past entry in a new session (timer-core D2 switches a running one).
    public func resume(entry: TimeEntry) async {
        await flushTitle()
        await perform { try await timer.resume(entry: entry) }
    }

    /// Runs a command that returns the new session.
    private func perform(_ command: () async throws -> ActiveSession) async {
        do {
            apply(try await command())
        } catch {
            report(error)
        }
    }

    func report(_ error: any Error) {
        let ended = (error as? TimerError) == .sessionChanged || (error as? TimerError) == .noActiveSession
        failure = ended ? TrackerStrings.sessionEnded : TrackerStrings.commandFailed(ErrorStrings.reason(error))
        LogCategory.tracker.logger.error("Command failed: \(String(describing: error), privacy: .private)")
    }
}
