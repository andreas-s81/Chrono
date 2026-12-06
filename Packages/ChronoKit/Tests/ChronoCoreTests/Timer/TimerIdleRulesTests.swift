import ChronoCore
import Foundation
import Testing

/// 09:00 on the test day; `t(m)` is `m` minutes later.
private let nineAM = Date(timeIntervalSince1970: 1_800_000_000)
private func t(_ minutes: Double) -> Date { nineAM.addingTimeInterval(minutes * 60) }

private let tagID = UUID()
private let running = TimerRules.start(SessionDraft(title: "Focus", tagIDs: [tagID], notes: "n"), at: nineAM)

@Suite("TimerRules: idle")
struct TimerIdleRulesTests {
    @Test("Criterion 9: removing idle time from 11:00 at 11:30 adds an idle pause and leaves 2 h, still running")
    func removeIdle() throws {
        let session = try TimerRules.removeIdle(from: t(120), of: running, at: t(150))
        #expect(session.pauses.map(\.startedAt) == [t(120)])
        #expect(session.pauses.map(\.endedAt) == [t(150)])
        #expect(session.pauses.map(\.kind) == [.idle])
        #expect(session.isRunning)
        #expect(TimerRules.activeDuration(of: session, at: t(150)) == .hours(2))
        #expect(TimerRules.activeDuration(of: session, at: t(160)) == .hours(2) + .minutes(10))
    }

    @Test("Answered late: only the time up to the return is removed")
    func removeIdleAnsweredLate() throws {
        let session = try TimerRules.removeIdle(from: t(120), until: t(150), of: running, at: t(160))
        #expect(session.pauses.map(\.startedAt) == [t(120)])
        #expect(session.pauses.map(\.endedAt) == [t(150)])
        #expect(TimerRules.activeDuration(of: session, at: t(160)) == .hours(2) + .minutes(10))
        let future = try TimerRules.removeIdle(from: t(120), until: t(500), of: running, at: t(160))
        #expect(future.pauses.map(\.endedAt) == [t(160)])
        #expect(try TimerRules.removeIdle(from: t(120), until: t(90), of: running, at: t(160)) == running)
    }

    @Test("Answered late: the new session starts at the return, never before the cut or after now")
    func splitAnsweredLate() throws {
        let late = try TimerRules.splitAtIdle(from: t(120), resumingAt: t(150), of: running, at: t(160))
        #expect(late.committed?.endedAt == t(120))
        #expect(late.next.firstStartedAt == t(150))
        let early = try TimerRules.splitAtIdle(from: t(120), resumingAt: t(60), of: running, at: t(160))
        #expect(early.next.firstStartedAt == t(120))
        let future = try TimerRules.splitAtIdle(from: t(120), resumingAt: t(500), of: running, at: t(160))
        #expect(future.next.firstStartedAt == t(160))
    }

    @Test("An idle start before the last boundary is clamped to it")
    func idleClampedToLastBoundary() throws {
        let paused = TimerRules.pause(running, at: t(60))
        let resumed = TimerRules.resume(paused, at: t(90))
        let session = try TimerRules.removeIdle(from: t(70), of: resumed, at: t(120))
        #expect(session.pauses.map(\.startedAt) == [t(60), t(90)])
        #expect(session.pauses.map(\.kind) == [.manual, .idle])
    }

    @Test("An idle start in the future adds nothing")
    func idleInTheFuture() throws {
        #expect(try TimerRules.removeIdle(from: t(200), of: running, at: t(150)) == running)
    }

    @Test("Criterion 9: splitting at 11:00 commits 09:00–11:00 and starts an empty session at 11:30")
    func split() throws {
        let (committed, next) = try TimerRules.splitAtIdle(from: t(120), of: running, at: t(150))
        let entry = try #require(committed)
        #expect(entry.startedAt == nineAM)
        #expect(entry.endedAt == t(120))
        #expect(entry.activeDuration == .hours(2))
        #expect(entry.title == "Focus")
        #expect(next == ActiveSession(title: "", firstStartedAt: t(150)))
    }

    @Test("Criterion 9: idle from 09:00:30 leaves too little to keep, so nothing is committed")
    func splitTooShort() throws {
        let (committed, next) = try TimerRules.splitAtIdle(from: t(0.5), of: running, at: t(150))
        #expect(committed == nil)
        #expect(next.firstStartedAt == t(150))
        #expect(next.title.isEmpty)
    }

    @Test("Criterion 9: idle operations on a paused session throw notRunning")
    func pausedSession() {
        let paused = TimerRules.pause(running, at: t(60))
        #expect(throws: TimerError.notRunning) { try TimerRules.removeIdle(from: t(70), of: paused, at: t(90)) }
        #expect(throws: TimerError.notRunning) { try TimerRules.splitAtIdle(from: t(70), of: paused, at: t(90)) }
    }

    @Test("Criterion 10: resuming an entry copies its title and tags, not its notes or pauses, from now")
    func resumingAnEntry() throws {
        let finished = TimerRules.resume(TimerRules.pause(running, at: t(30)), at: t(40))
        let entry = try TimerRules.entry(of: finished, at: t(60))
        let session = TimerRules.resuming(entry, at: t(300))
        #expect(session == ActiveSession(title: "Focus", firstStartedAt: t(300), tagIDs: [tagID]))
    }
}
