import Foundation
import os

/// The nudges (spec automation D2–D5): the morning nudge on a return to the Mac, the evening nudge planned ahead for
/// a running session, and what their answers do. Started once by the composition root. It changes a session only
/// after an answer, through `AutomationCommands`.
public actor NudgeAutomation {
    /// What it reads and where it acts.
    public struct Sources: Sendable {
        public let stores: Stores
        public let commands: AutomationCommands
        public let nudges: any NudgeCenter
        public let returns: any SessionEventSource
        public let days: any DayChangeSource
        public let time: any TimeSource
        public let calendar: Calendar
        /// The app's one notification permission.
        public let access: NotificationAccess

        public init(
            stores: Stores, commands: AutomationCommands, nudges: any NudgeCenter, returns: any SessionEventSource,
            days: any DayChangeSource, time: any TimeSource, calendar: Calendar, access: NotificationAccess
        ) {
            self.access = access
            self.stores = stores
            self.commands = commands
            self.nudges = nudges
            self.returns = returns
            self.days = days
            self.time = time
            self.calendar = calendar
        }
    }

    private let sources: Sources
    private let targets: DailyTargetService
    private let logger = LogCategory.automation.logger
    /// `.some(nil)` once read with no session; `nil` before the first read.
    private var session: ActiveSession??
    private var dismissed: EveningDismissal?
    /// What was last handed to the nudge center; `nil` before the first plan.
    private var planned: PlannedNudge??

    public init(sources: Sources) {
        self.sources = sources
        targets = DailyTargetService(stores: sources.stores, calendar: sources.calendar)
    }

    /// Runs until cancelled. Checks for the morning nudge once at the start: a launch counts as a return (D2).
    public func run() async {
        let sessions = sources.stores.activeSession.observe()
        let schedules = ScheduleRepository.observe(sources.stores.settings)
        let switches = sources.stores.settings.observeValue(TolerantNudgeSettings.self, for: .automationNudges)
        let returns = sources.returns.returns()
        let answers = sources.nudges.answers()
        let changes = sources.days.dayChanges()
        let permission = await sources.access.updates()
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.follow(sessions) }
            group.addTask {
                for await _ in schedules { await self.replan() }
            }
            group.addTask { await self.follow(switches) }
            group.addTask {
                for await date in returns { await self.cameBack(at: date) }
            }
            group.addTask {
                for await answer in answers { await self.answer(answer) }
            }
            group.addTask {
                for await _ in changes { await self.replan() }
            }
            group.addTask {
                for await state in permission where state == .authorized { await self.notificationsAllowed() }
            }
            group.addTask { await self.cameBack(at: self.sources.time.now) }
        }
    }

    /// An unlock, wake or launch at `date`: shows the morning nudge if D2 allows it, and remembers the day.
    public func cameBack(at date: Date) async {
        let calendar = sources.calendar
        let today = DayKey(date, calendar: calendar)
        do {
            let state = MorningNudgeState(
                now: date, today: try await targets.status(on: today),
                hasSession: try await sources.stores.activeSession.load() != nil,
                loggedToday: try await loggedAnything(on: today),
                lastNudged: try await sources.stores.settings.value(DayKey.self, for: .morningNudgeShown),
                window: await ScheduleRepository.load(from: sources.stores.settings).settings.coreWindow,
                isEnabled: await NudgeSettings.load(from: sources.stores.settings).settings.morning)
            guard MorningNudgeRules.shouldNudge(state, calendar: calendar) else { return }
            try await sources.stores.settings.setValue(today, for: .morningNudgeShown)
        } catch {
            logger.error("Checking for the morning nudge failed: \(String(describing: error), privacy: .private)")
            return
        }
        logger.notice("Showing the morning nudge")
        await sources.nudges.showMorningNudge()
    }

    /// What an answer does (D3, D5).
    public func answer(_ answer: NudgeAnswer) async {
        logger.notice("Nudge answered: \(String(describing: answer), privacy: .public)")
        do {
            switch answer {
            case .morningStart:
                // Only if nothing was started meanwhile: Start must not switch away from a session.
                guard try await sources.stores.activeSession.load() == nil else { return }
                _ = try await sources.commands.run(.start(title: nil, tags: []))
            case .morningNotToday:
                break
            case .eveningStop(let started):
                _ = try await sources.commands.stop(endingAt: nil, expecting: started)
            case .eveningKeepRunning(let started):
                dismissed = EveningDismissal(
                    session: started, day: DayKey(sources.time.now, calendar: sources.calendar))
                await replan()
            }
        } catch {
            logger.error("Applying the nudge answer failed: \(String(describing: error), privacy: .private)")
        }
    }

    /// Plans the evening nudge again even if nothing changed: notifications were just allowed, and the nudge center
    /// skipped the plan without them (D4).
    private func notificationsAllowed() async {
        planned = nil
        await replan()
    }

    /// Plans the evening nudge again from the stored session and settings.
    public func replan() async {
        guard let session else { return }
        let window = await ScheduleRepository.load(from: sources.stores.settings).settings.coreWindow
        let enabled = await NudgeSettings.load(from: sources.stores.settings).settings.evening
        let nudge = EveningNudgePlanner.plan(
            session: session, window: window, isEnabled: enabled, dismissed: dismissed, now: sources.time.now,
            calendar: sources.calendar)
        guard planned != .some(nudge) else { return }
        planned = .some(nudge)
        logger.notice("Evening nudge planned: \(nudge != nil, privacy: .public)")
        await sources.nudges.replaceEveningNudge(with: nudge)
    }

    private func follow(_ sessions: AsyncThrowingStream<ActiveSession?, any Error>) async {
        await Resubscription.follow(
            { sources.stores.activeSession.observe() }, first: sessions,
            failed: { logger.error("Watching the session failed: \(String(describing: $0), privacy: .private)") },
            apply: { await apply($0) })
    }

    private func follow(_ switches: AsyncThrowingStream<TolerantNudgeSettings?, any Error>) async {
        await Resubscription.follow(
            { sources.stores.settings.observeValue(TolerantNudgeSettings.self, for: .automationNudges) },
            first: switches,
            failed: {
                logger.error("Watching the nudge switches failed: \(String(describing: $0), privacy: .private)")
            },
            apply: { _ in await replan() })
    }

    private func apply(_ new: ActiveSession?) async {
        let hadSession = (session ?? nil) != nil
        session = .some(new)
        // A session started any other way withdraws the morning nudge (D3).
        if new != nil, !hadSession { await sources.nudges.withdrawMorningNudge() }
        await replan()
    }

    private func loggedAnything(on day: DayKey) async throws -> Bool {
        guard let interval = TimelineSpan.interval(of: [day], calendar: sources.calendar) else { return false }
        return !(try await sources.stores.entries.entries(overlapping: interval)).isEmpty
    }
}

/// `NudgeSettings` as observed: a value that can't be read is `nil` instead of ending the stream, so a later save
/// from the card is still seen.
struct TolerantNudgeSettings: Codable, Sendable {
    let value: NudgeSettings?

    init(from decoder: any Decoder) throws {
        value = try? NudgeSettings(from: decoder)
    }

    func encode(to encoder: any Encoder) throws {
        try value?.encode(to: encoder)
    }
}
