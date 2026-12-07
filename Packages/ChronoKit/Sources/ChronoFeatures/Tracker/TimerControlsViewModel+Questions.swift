import ChronoCore
import Foundation

/// A question about the current session, asked before anything is taken away from it (spec tracker D8, D9).
public struct TimerQuestion: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// The lunch rule proposes `deduction` from `worked`.
        case lunch(deduction: Duration, worked: Duration)
        case tooShort
        case discard
    }

    public enum Answer: Sendable, Equatable {
        case deduct, keepFullTime, discard, cancel
    }

    /// The session's `firstStartedAt`: the answer counts for that session only (D19).
    public let session: Date
    public let kind: Kind
    /// Where the entry ends if logged; `nil` for when the answer is given. Set for "Stop at 18:30" (spec automation
    /// D6, D7).
    public var endingAt: Date?

    public var answers: [Answer] {
        switch kind {
        case .lunch: [.deduct, .keepFullTime, .cancel]
        case .tooShort, .discard: [.discard, .cancel]
        }
    }
}

extension TimerControlsViewModel {
    /// ⌘↩ and the Log Entry button: commits, first asking about the lunch deduction or, with Auto-deduct, taking it
    /// off (D8, spec schedule D34). With `end`, the entry ends then instead of now: the question that `automation`
    /// asks in the panel (spec automation D7).
    public func requestLog(endingAt end: Date? = nil) async {
        await flushTitle()
        guard let session else { return }
        let settings = await ScheduleRepository.load(from: stores.settings).settings
        let now = time.now
        var ended = session
        do {
            if let end { ended = try TimerRules.ended(session, at: end, now: now) }
        } catch {
            report(error)
            return
        }
        let at = end ?? now
        switch settings.automation.lunchDecision(for: ended, at: at) {
        case .ask(let deduction):
            let worked = TimerRules.activeDuration(of: ended, at: at)
            question = TimerQuestion(
                session: session.firstStartedAt, kind: .lunch(deduction: deduction, worked: worked), endingAt: end)
        case .deduct(let deduction):
            LogCategory.tracker.logger.notice(
                "Deducting lunch automatically: \(deduction.wholeMinutes, privacy: .public) min")
            await commit(session.firstStartedAt, endingAt: end, deducting: deduction)
        case .none:
            await commit(session.firstStartedAt, endingAt: end, deducting: .zero)
        }
    }

    public func requestDiscard() {
        guard let session else { return }
        question = TimerQuestion(session: session.firstStartedAt, kind: .discard)
    }

    /// `asked` is the question the alert showed, which may no longer be the current one.
    public func answer(_ answer: TimerQuestion.Answer, to asked: TimerQuestion) async {
        if question == asked { question = nil }
        switch (answer, asked.kind) {
        case (.deduct, .lunch(let deduction, _)):
            await commit(asked.session, endingAt: asked.endingAt, deducting: deduction)
        case (.keepFullTime, .lunch): await commit(asked.session, endingAt: asked.endingAt, deducting: .zero)
        case (.discard, _): await discard(asked.session)
        case (.cancel, _), (.deduct, _), (.keepFullTime, _): break
        }
    }

    private func commit(_ session: Date, endingAt end: Date?, deducting deduction: Duration) async {
        do {
            lastLogged = try await timer.commit(endingAt: end, deducting: deduction, expecting: session)
            apply(nil)
        } catch .tooShort {
            question = TimerQuestion(session: session, kind: .tooShort)
        } catch {
            report(error)
        }
    }

    private func discard(_ session: Date) async {
        do {
            try await timer.discard(expecting: session)
            apply(nil)
        } catch {
            report(error)
        }
    }
}
