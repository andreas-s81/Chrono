import ChronoCore
import Foundation
import Testing

/// 10:00 on the test day; `t(m)` is `m` minutes later (negative for earlier).
private let tenAM = Date(timeIntervalSince1970: 1_800_000_000)
private func t(_ minutes: Double) -> Date { tenAM.addingTimeInterval(minutes * 60) }

private let draft = SessionDraft(title: "Focus", tagIDs: [UUID()], notes: "batch emitter")

@Suite("TimerRules: start, pause, resume")
struct TimerRulesStateTests {
    @Test("Start makes a running session with the draft's title, tags and notes and no pauses")
    func start() {
        let session = TimerRules.start(draft, at: tenAM)
        #expect(session.title == "Focus")
        #expect(session.tagIDs == draft.tagIDs)
        #expect(session.notes == "batch emitter")
        #expect(session.firstStartedAt == tenAM)
        #expect(session.pauses.isEmpty)
        #expect(session.isRunning)
    }

    @Test("Pause opens a pause at now; resume closes it as a manual pause")
    func pauseAndResume() {
        let paused = TimerRules.pause(TimerRules.start(draft, at: tenAM), at: t(30))
        #expect(paused.pausedSince == t(30))
        let resumed = TimerRules.resume(paused, at: t(45))
        #expect(resumed.isRunning)
        #expect(resumed.pauses.map(\.startedAt) == [t(30)])
        #expect(resumed.pauses.map(\.endedAt) == [t(45)])
        #expect(resumed.pauses.map(\.kind) == [.manual])
    }

    @Test("Pausing a paused session or resuming a running one changes nothing")
    func idempotent() {
        let running = TimerRules.start(draft, at: tenAM)
        let paused = TimerRules.pause(running, at: t(10))
        #expect(TimerRules.resume(running, at: t(20)) == running)
        #expect(TimerRules.pause(paused, at: t(20)) == paused)
    }

    @Test("A pause and resume in the same millisecond stores no pause")
    func zeroLengthPauseDropped() {
        let session = TimerRules.start(draft, at: tenAM)
        let resumed = TimerRules.resume(TimerRules.pause(session, at: t(5)), at: t(5))
        #expect(resumed.pauses.isEmpty)
        #expect(resumed.isRunning)
    }

    @Test("Active time is the span so far minus the pauses; paused, it stands still")
    func activeDuration() {
        var session = TimerRules.start(draft, at: tenAM)
        session = TimerRules.resume(TimerRules.pause(session, at: t(30)), at: t(45))
        #expect(TimerRules.activeDuration(of: session, at: t(60)) == .seconds(45 * 60))
        let paused = TimerRules.pause(session, at: t(60))
        #expect(TimerRules.activeDuration(of: paused, at: t(600)) == .seconds(45 * 60))
    }

    @Test("A sleep of days counts in full, measured from the saved times")
    func sleepCounts() {
        let session = TimerRules.start(draft, at: tenAM)
        #expect(TimerRules.activeDuration(of: session, at: t(3 * 24 * 60)) == .seconds(3 * 24 * 60 * 60))
    }

    @Test("Criterion 5: a clock set back an hour neither lowers active time nor starts a pause in the past")
    func clockSetBackwards() {
        var session = TimerRules.start(draft, at: tenAM)
        session = TimerRules.resume(TimerRules.pause(session, at: t(30)), at: t(45))
        let before = TimerRules.activeDuration(of: session, at: t(45))
        #expect(TimerRules.activeDuration(of: session, at: t(-15)) == before)
        let paused = TimerRules.pause(session, at: t(-15))
        #expect(paused.pausedSince == t(45))
        let resumed = TimerRules.resume(paused, at: t(-10))
        #expect(resumed.pauses.count == 1)
    }
}

@Suite("TimerRules: committing an entry")
struct TimerRulesEntryTests {
    /// Criterion 2: start 10:00, pause 10:30–10:45 and 11:00–11:20.
    private func twoPauses() -> ActiveSession {
        var session = TimerRules.start(draft, at: tenAM)
        session = TimerRules.resume(TimerRules.pause(session, at: t(30)), at: t(45))
        return TimerRules.resume(TimerRules.pause(session, at: t(60)), at: t(80))
    }

    @Test("Criterion 2: the entry spans 10:00–12:00 with both pauses and 1h 25m active")
    func criterionTwo() throws {
        let session = twoPauses()
        let entry = try TimerRules.entry(of: session, at: t(120))
        #expect(entry.startedAt == tenAM)
        #expect(entry.endedAt == t(120))
        #expect(entry.pauses == session.pauses)
        #expect(entry.activeDuration == .seconds(85 * 60))
        #expect(entry.title == "Focus")
        #expect(entry.tagIDs == draft.tagIDs)
        #expect(entry.notes == "batch emitter")
        #expect(try entry.validated() == entry)
    }

    @Test("Criterion 6 (D1): a paused session ends at its pause; the open pause isn't part of the entry")
    func pausedEndsAtPause() throws {
        let paused = TimerRules.pause(TimerRules.start(draft, at: tenAM), at: t(120))
        let entry = try TimerRules.entry(of: paused, at: t(240))
        #expect(entry.endedAt == t(120))
        #expect(entry.activeDuration == .seconds(2 * 60 * 60))
        #expect(entry.pauses.isEmpty)
    }

    @Test("Criterion 8: 59 s is too short, 60 s commits")
    func minimum() throws {
        let session = TimerRules.start(draft, at: tenAM)
        #expect(throws: TimerError.tooShort(minimum: .minutes(1))) {
            try TimerRules.entry(of: session, at: tenAM.addingTimeInterval(59.999))
        }
        #expect(try TimerRules.entry(of: session, at: t(1)).activeDuration == .seconds(60))
        #expect(TimerRules.minimumCommittable == .minutes(1))
    }

    @Test("Criterion 8: a lunch deduction is a pause, merged with the pauses it overlaps")
    func lunchPause() throws {
        let sixHours = TimerRules.start(draft, at: tenAM)
        let lunch = Pause(startedAt: t(120), endedAt: t(165))
        let entry = try TimerRules.entry(of: sixHours, at: t(360), lunch: lunch)
        #expect(entry.activeDuration == .hours(5) + .minutes(15))
        #expect(entry.pauses.map { [$0.startedAt, $0.endedAt] } == [[t(120), t(165)]])

        var coffee = sixHours
        coffee.pauses = [Pause(startedAt: t(30), endedAt: t(40)), Pause(startedAt: t(150), endedAt: t(170))]
        let merged = try TimerRules.entry(of: coffee, at: t(360), lunch: lunch)
        #expect(merged.pauses.map { [$0.startedAt, $0.endedAt] } == [[t(30), t(40)], [t(120), t(170)]])
        #expect(merged.activeDuration == .hours(6) - .minutes(60))

        #expect(throws: TimerError.invalidPause(.pauseOutsideSpan)) {
            try TimerRules.entry(of: sixHours, at: t(360), lunch: Pause(startedAt: t(340), endedAt: t(385)))
        }
        #expect(throws: TimerError.tooShort(minimum: .minutes(1))) {
            try TimerRules.entry(of: sixHours, at: t(45.5), lunch: Pause(startedAt: tenAM, endedAt: t(45)))
        }
    }

    @Test("The committed time is truncated once and matches what the clock shows at that instant")
    func matchesTheClock() throws {
        let session = twoPauses()
        let now = t(120).addingTimeInterval(0.987)
        let shown = TimerRules.activeDuration(of: session, at: now)
            .formatted(DurationFormat.clock.locale(Locale(identifier: "en_US_POSIX")))
        let committed = try TimerRules.entry(of: session, at: now).activeDuration
            .formatted(DurationFormat.clock.locale(Locale(identifier: "en_US_POSIX")))
        #expect(shown == "01:25:00")
        #expect(committed == shown)
    }
}
