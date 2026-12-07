import Foundation

/// The question after idle time and what each answer does (spec schedule D11).
extension ScheduleAutomation {
    /// The open question (`nil` when there is none) now, then after every change.
    public func prompts() -> AsyncStream<IdlePrompt?> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<IdlePrompt?>.makeStream(bufferingPolicy: .bufferingNewest(1))
        subscribers[id] = continuation
        continuation.yield(prompt)
        continuation.onTermination = { [weak self] _ in
            Task { await self?.unsubscribe(id) }
        }
        return stream
    }

    /// Applies the first answer to the open question; any other answer is ignored.
    public func answer(_ answer: IdleAnswer) async {
        guard let question = prompt, question.id == answer.promptID else { return }
        publish(nil)
        await reminders.withdrawIdlePrompt()
        logger.notice("Idle time answered: \(String(describing: answer.choice), privacy: .public)")
        do {
            // The store may be ahead of the observation: only act on the session the question was about, and tell
            // the timer which one it is, so a session started meanwhile is left alone.
            let session = try await stores.activeSession.load()
            guard Self.fits(question.period, session), let started = session?.firstStartedAt else { return }
            let period = question.period
            switch answer.choice {
            case .keep:
                break
            case .removeIdle:
                _ = try await timer.removeIdle(from: period.start, until: period.end, expecting: started)
            case .split:
                _ = try await timer.splitAtIdle(from: period.start, resumingAt: period.end, expecting: started)
            case .stop:
                guard question.offersStop else { return }
                await stopHandler?.stopAtIdle(period.start, expecting: started)
            }
        } catch {
            logger.error("Applying the idle answer failed: \(String(describing: error), privacy: .private)")
        }
    }

    /// Asks about `period`, or widens the open question to cover it too.
    func offer(_ period: IdlePeriod) async {
        guard let running = watched else { return }
        let clamped = IdlePeriod(start: max(period.start, running.lastBoundary), end: period.end)
        guard clamped.end > clamped.start else { return }
        let merged = IdleRules.merge(prompt?.period, clamped)
        guard merged != prompt?.period else { return }
        let offersStop =
            stopHandler != nil
            && settings.map { IdleRules.offersStop(merged, window: $0.coreWindow, calendar: calendar) } == true
        let question = IdlePrompt(period: merged, offersStop: offersStop)
        publish(question)
        logger.notice("Idle for \(merged.duration.wholeMinutes, privacy: .public) min; asking")
        await reminders.showIdlePrompt(question)
    }

    /// Drops the question once its session was paused, stopped or replaced, or automation was switched off.
    func dropStalePrompt() async {
        guard let question = prompt, !Self.fits(question.period, watched) else { return }
        publish(nil)
        logger.notice("Dropped the idle question: the session changed")
        await reminders.withdrawIdlePrompt()
    }

    /// Whether `session` still runs as it did when the idle stretch happened.
    private static func fits(_ period: IdlePeriod, _ session: ActiveSession?) -> Bool {
        guard let session, session.isRunning else { return false }
        return session.lastBoundary <= period.start
    }

    private func publish(_ new: IdlePrompt?) {
        prompt = new
        for continuation in subscribers.values { continuation.yield(new) }
    }

    private func unsubscribe(_ id: UUID) {
        subscribers[id] = nil
    }
}
