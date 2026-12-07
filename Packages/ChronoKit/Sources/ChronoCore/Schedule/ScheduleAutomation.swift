import Foundation

/// The module's automations (spec schedule "Services"): plans break reminders, watches for idle time while a session
/// runs, turns the user's answer into timer commands and runs the daily holiday check. Started once by the
/// composition root. It changes a session only after an answer.
public actor ScheduleAutomation {
    /// Waits between two idle checks; `Task.sleep` in the app, `ManualSleep` in tests. It schedules checks and
    /// measures no time.
    public typealias Sleep = @Sendable (Duration) async throws -> Void

    /// How often the idle time is read (D10).
    public struct Polling: Sendable {
        public var whileActive: Duration
        public var whileIdle: Duration

        public init(whileActive: Duration = .seconds(30), whileIdle: Duration = .seconds(2)) {
            self.whileActive = whileActive
            self.whileIdle = whileIdle
        }
    }

    let stores: Stores
    let timer: TimerService
    let reminders: any ReminderCenter
    let idle: any IdleSource
    let time: any TimeSource
    private let sync: HolidaySync
    private let days: any DayChangeSource
    private let polling: Polling
    private let sleep: Sleep
    let calendar: Calendar
    private let access: NotificationAccess
    /// Carries out the overnight Stop (spec automation D6); without one, Stop is never offered.
    let stopHandler: (any IdleStopHandler)?
    let logger = LogCategory.schedule.logger

    /// `nil` until both have been read once; nothing is planned before that.
    var session: ActiveSession??
    var settings: ScheduleSettings?
    var prompt: IdlePrompt?
    var tracker = IdleTracker()
    private var poller: Task<Void, Never>?
    private var planned: [PlannedReminder]?
    private var planning: Task<Void, Never>?
    let subscribers = Broadcast<IdlePrompt?>(bufferingPolicy: .bufferingNewest(1))

    public init(
        stores: Stores, timer: TimerService, reminders: any ReminderCenter, idle: any IdleSource, sync: HolidaySync,
        days: any DayChangeSource, time: any TimeSource, calendar: Calendar, access: NotificationAccess,
        stopHandler: (any IdleStopHandler)? = nil, polling: Polling = Polling(),
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) }
    ) {
        self.calendar = calendar
        self.access = access
        self.stopHandler = stopHandler
        self.stores = stores
        self.timer = timer
        self.reminders = reminders
        self.idle = idle
        self.sync = sync
        self.days = days
        self.time = time
        self.polling = polling
        self.sleep = sleep
    }

    /// Whether the idle time is being read; only while a session runs with automation on.
    public var isPolling: Bool { poller != nil }

    /// Runs until cancelled.
    public func run() async {
        let sessions = stores.activeSession.observe()
        let schedules = ScheduleRepository.observe(stores.settings)
        let sleeps = idle.sleepEvents()
        let answers = reminders.idleAnswers()
        let changes = days.dayChanges()
        let permission = await access.updates()
        await reminders.withdrawIdlePrompt()
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.follow(sessions) }
            group.addTask {
                for await loaded in schedules { await self.apply(settings: loaded.settings) }
            }
            group.addTask {
                for await event in sleeps { await self.handle(event) }
            }
            group.addTask {
                for await answer in answers { await self.answer(answer) }
            }
            // Reminders planned without permission were dropped by the center: plan them again once it arrives.
            group.addTask {
                for await state in permission where state == .authorized { await self.replan() }
            }
            group.addTask { [sync] in
                await sync.dailyCheck()
                for await _ in changes { await sync.dailyCheck() }
            }
        }
        stopPolling()
    }

    /// Plans the reminders again, for when notifications were just allowed.
    func replan() async {
        planned = nil
        await plan()
    }

    private func follow(_ sessions: AsyncThrowingStream<ActiveSession?, any Error>) async {
        await Resubscription.follow(
            { stores.activeSession.observe() }, first: sessions, sleep: sleep,
            failed: { logger.error("Watching the session failed: \(String(describing: $0), privacy: .private)") },
            apply: { await apply(session: $0) })
    }

    private func apply(session new: ActiveSession?) async {
        if let old = session, Self.run(of: old) != Self.run(of: new) { tracker.reset() }
        session = .some(new)
        await react()
    }

    private func apply(settings new: ScheduleSettings) async {
        settings = new
        await react()
    }

    /// The stretch being timed: it changes when the session is started, paused, resumed or replaced.
    private static func run(of session: ActiveSession?) -> [Date]? {
        guard let session, session.isRunning else { return nil }
        return [session.firstStartedAt, session.lastBoundary]
    }

    /// The running session to watch, when automation is on.
    var watched: ActiveSession? {
        guard settings?.automation.isEnabled == true, let current = session ?? nil, current.isRunning else {
            return nil
        }
        return current
    }

    private func react() async {
        guard session != nil, settings != nil else { return }
        if watched == nil {
            stopPolling()
            tracker.reset()
        } else {
            startPolling()
        }
        await dropStalePrompt()
        await plan()
    }

    private func plan() async {
        guard let session, let settings else { return }
        let reminders = ReminderPlanner.plan(session: session, settings: settings, now: time.now)
        guard reminders != planned else { return }
        planned = reminders
        // One after the other, so an older plan can't overtake a newer one.
        let previous = planning
        let center = self.reminders
        let task = Task {
            await previous?.value
            await center.replacePlanned(with: reminders)
        }
        planning = task
        logger.notice("Planned \(reminders.count, privacy: .public) break reminders")
        await task.value
    }

    private func startPolling() {
        guard poller == nil else { return }
        poller = Task { [weak self, sleep] in
            while !Task.isCancelled {
                guard let pause = await self?.pollOnce() else { return }
                // try? best effort: cancelling the loop is the only error, and the condition above ends it.
                try? await sleep(pause)
            }
        }
    }

    private func stopPolling() {
        poller?.cancel()
        poller = nil
    }

    private func pollOnce() async -> Duration {
        guard watched != nil, let threshold = settings?.automation.idleThreshold else { return polling.whileActive }
        if let period = tracker.poll(idle: idle.secondsSinceLastInput(), at: time.now, threshold: threshold) {
            await offer(period)
        }
        return tracker.isIdle ? polling.whileIdle : polling.whileActive
    }

    private func handle(_ event: SleepEvent) async {
        guard watched != nil, let threshold = settings?.automation.idleThreshold else { return }
        switch event {
        case .willSleep(let date):
            tracker.willSleep(at: date)
        case .didWake(let date):
            if let period = tracker.didWake(at: date, idle: idle.secondsSinceLastInput(), threshold: threshold) {
                await offer(period)
            }
        }
    }
}
