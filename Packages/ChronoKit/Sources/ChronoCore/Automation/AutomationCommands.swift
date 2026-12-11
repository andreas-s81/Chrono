import Foundation

/// What a command did (spec automation D7).
public enum AutomationOutcome: Sendable, Equatable {
    /// Done; the session afterwards, `nil` when none runs.
    case done(ActiveSession?)
    /// Nothing was logged: the lunch rule proposes a deduction, so Chrono asks first. `endingAt` is the end the
    /// question is about, `nil` for now.
    case askedAboutLunch(endingAt: Date?)
}

/// The current session as the Current Session intent returns it (D8).
public struct SessionSummary: Sendable, Equatable {
    public let title: String
    public let tagNames: [String]
    public let active: Duration
    public let isRunning: Bool

    public init(title: String, tagNames: [String], active: Duration, isRunning: Bool) {
        self.title = title
        self.tagNames = tagNames
        self.active = active
        self.isRunning = isRunning
    }
}

/// Why a command was refused. Nothing was changed.
public enum AutomationError: Error, Sendable, Equatable {
    /// No tag, or only an archived one, has this name or short code.
    case unknownTag(String)
    case timer(TimerError)
}

/// The one way intents, `chrono://` URLs, nudge actions and the overnight stop reach the timer (spec automation
/// "Design"). It switches on start (D11) and discards a session too short to log. About lunch it follows
/// `Automation.lunchDecision`: it hands a question to `askAboutLunch` and logs nothing, or with Auto-deduct logs with
/// the deduction (D7, schedule D34).
public actor AutomationCommands {
    /// Shows the lunch question for the current session, ending at the given time or now. The menu-bar panel in the
    /// app.
    public typealias AskAboutLunch = @Sendable (_ endingAt: Date?) async -> Void

    private let stores: Stores
    private let timer: TimerService
    private let time: any TimeSource
    private let calendar: Calendar
    private let askAboutLunch: AskAboutLunch
    /// The default title's built-in text (schedule D24), for a start that names none.
    private let builtInTitle: String
    private let logger = LogCategory.automation.logger

    public init(
        stores: Stores, timer: TimerService, time: any TimeSource, calendar: Calendar, builtInTitle: String,
        askAboutLunch: @escaping AskAboutLunch
    ) {
        self.stores = stores
        self.timer = timer
        self.time = time
        self.calendar = calendar
        self.builtInTitle = builtInTitle
        self.askAboutLunch = askAboutLunch
    }

    /// Runs `command`.
    public func run(_ command: AutomationCommand) async throws(AutomationError) -> AutomationOutcome {
        switch command {
        case .start(let title, let tags): try await start(title: title, tags: tags)
        case .stop: try await stop(endingAt: nil)
        case .pause: .done(try await timerCall { () async throws(TimerError) in try await timer.pause() })
        case .resume: .done(try await timerCall { () async throws(TimerError) in try await timer.resume() })
        case .toggle: .done(try await timerCall { () async throws(TimerError) in try await timer.toggle() })
        }
    }

    /// Logs the session, ending at `end` (nil: now), or asks about lunch first. With `expecting`, only the session
    /// that started then.
    public func stop(endingAt end: Date?, expecting: Date? = nil) async throws(AutomationError) -> AutomationOutcome {
        let session = try await current()
        guard let session, expecting == nil || session.firstStartedAt == expecting else {
            throw .timer(expecting == nil ? .noActiveSession : .sessionChanged)
        }
        let lunch: Pause?
        switch try await lunchDecision(for: session, endingAt: end) {
        case .ask:
            logger.notice("Stop from outside: asking about the lunch deduction first")
            await askAboutLunch(end)
            return .askedAboutLunch(endingAt: end)
        case .deduct(let automatic): lunch = automatic
        case .none: lunch = nil
        }
        let started = session.firstStartedAt
        do {
            _ = try await timer.commit(endingAt: end, lunch: lunch, expecting: started)
            logger.notice("Logged the session from outside")
        } catch .tooShort {
            try await timerCall { () async throws(TimerError) in try await timer.discard(expecting: started) }
            logger.notice("Discarded a session too short to log, from outside")
        } catch {
            throw .timer(error)
        }
        return .done(nil)
    }

    /// The current session for the Current Session intent (D8), or `nil` when none exists.
    public func summary() async throws(AutomationError) -> SessionSummary? {
        guard let session = try await current() else { return nil }
        let names = Dictionary(uniqueKeysWithValues: try await allTags(includeArchived: true).map { ($0.id, $0.name) })
        return SessionSummary(
            title: session.title, tagNames: session.tagIDs.compactMap { names[$0] },
            active: TimerRules.activeDuration(of: session, at: time.now), isRunning: session.isRunning)
    }

    /// The tags an intent can start with: not archived, in the catalog's order (D8).
    public func startableTags() async throws(AutomationError) -> [Tag] {
        TagRules.sorted(try await allTags(includeArchived: false))
    }

    private func allTags(includeArchived: Bool) async throws(AutomationError) -> [Tag] {
        do {
            return try await stores.tags.tags(includeArchived: includeArchived)
        } catch {
            throw .timer(.persistence(Self.persistence(error)))
        }
    }

    private func start(title: String?, tags: [TagReference]) async throws(AutomationError) -> AutomationOutcome {
        let tagIDs = try await resolve(tags)
        var lunch: Pause?
        if let running = try await current() {
            switch try await lunchDecision(for: running, endingAt: nil) {
            case .ask:
                logger.notice("Start from outside would log a session: asking about the lunch deduction first")
                await askAboutLunch(nil)
                return .askedAboutLunch(endingAt: nil)
            case .deduct(let automatic): lunch = automatic
            case .none: break
            }
        }
        // Without a title, the default one (schedule D24), as for a start inside Chrono.
        let resolved = await DefaultTitle.resolve(title ?? "", settings: stores.settings, builtIn: builtInTitle)
        let draft = SessionDraft(title: resolved, tagIDs: tagIDs)
        let started = try await timerCall { () async throws(TimerError) in
            try await timer.start(draft, lunch: lunch)
        }
        logger.notice("Started a session from outside with \(tagIDs.count, privacy: .public) tags")
        return .done(started)
    }

    /// The tags meant, in the order given and without repeats; archived tags don't count.
    private func resolve(_ references: [TagReference]) async throws(AutomationError) -> [Tag.ID] {
        guard !references.isEmpty else { return [] }
        let tags = try await allTags(includeArchived: false)
        var ids: [Tag.ID] = []
        for reference in references {
            guard let tag = tags.first(where: reference.matches) else { throw .unknownTag(reference.text) }
            if !ids.contains(tag.id) { ids.append(tag.id) }
        }
        return ids
    }

    /// What to do about lunch if the session were logged ending at `end` (nil: now); an automatic deduction is
    /// logged (schedule D34).
    private func lunchDecision(for session: ActiveSession, endingAt end: Date?) async throws(AutomationError)
        -> LunchDecision
    {
        let automation = await ScheduleRepository.load(from: stores.settings).settings.automation
        let now = time.now
        let ended =
            if let end {
                try timerRule { () throws(TimerError) in try TimerRules.ended(session, at: end, now: now) }
            } else {
                session
            }
        let decision = automation.lunchDecision(for: ended, at: end ?? now, calendar: calendar)
        if case .deduct(let lunch) = decision {
            logger.notice("Deducting lunch automatically: \(lunch.duration.wholeMinutes, privacy: .public) min")
        }
        return decision
    }

    private func current() async throws(AutomationError) -> ActiveSession? {
        do {
            return try await stores.activeSession.load()
        } catch {
            throw .timer(.persistence(Self.persistence(error)))
        }
    }

    private func timerCall<T>(_ call: () async throws(TimerError) -> T) async throws(AutomationError) -> T {
        do { return try await call() } catch { throw .timer(error) }
    }

    private func timerRule<T>(_ rule: () throws(TimerError) -> T) throws(AutomationError) -> T {
        do { return try rule() } catch { throw .timer(error) }
    }

    private static func persistence(_ error: any Error) -> PersistenceError {
        error as? PersistenceError ?? .storageUnavailable(path: "", underlying: String(describing: error))
    }
}

extension AutomationCommands: IdleStopHandler {
    /// "Stop at 18:30" in the idle prompt (D6).
    public func stopAtIdle(_ end: Date, expecting: Date) async {
        do {
            _ = try await stop(endingAt: end, expecting: expecting)
        } catch {
            logger.error("Stopping at the idle start failed: \(String(describing: error), privacy: .private)")
        }
    }
}
