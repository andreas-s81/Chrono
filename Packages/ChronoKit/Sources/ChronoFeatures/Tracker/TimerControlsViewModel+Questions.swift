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

    public var answers: [Answer] {
        switch kind {
        case .lunch: [.deduct, .keepFullTime, .cancel]
        case .tooShort, .discard: [.discard, .cancel]
        }
    }
}

extension TimerControlsViewModel {
    /// ⌘↩ and the Log Entry button: commits, or first asks about the lunch deduction (D8).
    public func requestLog() async {
        await flushTitle()
        guard let session else { return }
        let settings = await ScheduleRepository.load(from: stores.settings).settings
        let now = time.now
        if let deduction = settings.automation.proposedLunchDeduction(for: session, at: now) {
            let worked = TimerRules.activeDuration(of: session, at: now)
            question = TimerQuestion(
                session: session.firstStartedAt, kind: .lunch(deduction: deduction, worked: worked))
            return
        }
        await commit(session.firstStartedAt, deducting: .zero)
    }

    public func requestDiscard() {
        guard let session else { return }
        question = TimerQuestion(session: session.firstStartedAt, kind: .discard)
    }

    /// `asked` is the question the alert showed, which may no longer be the current one.
    public func answer(_ answer: TimerQuestion.Answer, to asked: TimerQuestion) async {
        if question == asked { question = nil }
        switch (answer, asked.kind) {
        case (.deduct, .lunch(let deduction, _)): await commit(asked.session, deducting: deduction)
        case (.keepFullTime, .lunch): await commit(asked.session, deducting: .zero)
        case (.discard, _): await discard(asked.session)
        case (.cancel, _), (.deduct, _), (.keepFullTime, _): break
        }
    }

    private func commit(_ session: Date, deducting deduction: Duration) async {
        do {
            lastLogged = try await timer.commit(deducting: deduction, expecting: session)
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
