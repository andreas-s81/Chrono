import ChronoCore
import Foundation
import Testing

/// 10:00 on the test day; `t(m)` is `m` minutes later.
private let tenAM = Date(timeIntervalSince1970: 1_800_000_000)
private func t(_ minutes: Double) -> Date { tenAM.addingTimeInterval(minutes * 60) }
private func span(_ from: Double, _ to: Double) -> DateInterval { DateInterval(start: t(from), end: t(to)) }

/// Criterion 12's entry: 10:00–12:00, paused 10:30–10:45 and 11:00–11:20, 1h 25m active, minus `deduction`.
private func entry(deduction: Duration = .zero) -> TimeEntry {
    TimeEntry(
        title: "Focus", startedAt: tenAM, endedAt: t(120), activeDuration: .minutes(85) - deduction,
        pauses: [Pause(startedAt: t(30), endedAt: t(45)), Pause(startedAt: t(60), endedAt: t(80))])
}

/// One change through `PauseEditing.applying`, the one way pauses are edited.
private func adding(_ interval: DateInterval, to entry: TimeEntry) throws(TimerError) -> TimeEntry {
    try PauseEditing.applying(removed: [], changed: [], added: [interval], to: entry)
}
private func moving(_ id: Pause.ID, to interval: DateInterval, in entry: TimeEntry) throws(TimerError) -> TimeEntry {
    try PauseEditing.applying(removed: [], changed: [moved(id, interval)], added: [], to: entry)
}
private func removing(_ id: Pause.ID, from entry: TimeEntry) throws(TimerError) -> TimeEntry {
    try PauseEditing.applying(removed: [id], changed: [], added: [], to: entry)
}
private func adding(_ interval: DateInterval, to session: ActiveSession, at now: Date) throws(TimerError)
    -> ActiveSession
{
    try PauseEditing.applying(removed: [], changed: [], added: [interval], to: session, at: now)
}
private func moving(_ id: Pause.ID, to interval: DateInterval, in session: ActiveSession, at now: Date)
    throws(TimerError) -> ActiveSession
{
    try PauseEditing.applying(removed: [], changed: [moved(id, interval)], added: [], to: session, at: now)
}
private func removing(_ id: Pause.ID, from session: ActiveSession, at now: Date) throws(TimerError) -> ActiveSession {
    try PauseEditing.applying(removed: [id], changed: [], added: [], to: session, at: now)
}
/// Pause `id` at `interval`; `applying` keeps the pause's own kind.
private func moved(_ id: Pause.ID, _ interval: DateInterval) -> Pause {
    Pause(id: id, startedAt: interval.start, endedAt: interval.end, kind: .manual)
}

@Suite("PauseEditing: entries")
struct PauseEditingEntryTests {
    @Test("Adding 11:40–11:50 gives three pauses, sorted, and 1h 15m; the new pause is manual")
    func add() throws {
        let edited = try adding(span(100, 110), to: entry())
        #expect(edited.pauses.map(\.startedAt) == [t(30), t(60), t(100)])
        #expect(edited.pauses.last?.kind == .manual)
        #expect(edited.activeDuration == .minutes(75))
    }

    @Test("Adding an overlapping pause, or one past the end, is refused with the reason")
    func addInvalid() {
        #expect(throws: TimerError.invalidPause(.pausesOverlap)) { try adding(span(40, 50), to: entry()) }
        #expect(throws: TimerError.invalidPause(.pauseOutsideSpan)) {
            try adding(span(110, 130), to: entry())
        }
        #expect(throws: TimerError.invalidPause(.emptyPause)) { try adding(span(100, 100), to: entry()) }
    }

    @Test("Moving the first pause to 10:30–11:00 gives 1h 10m and keeps its id and kind")
    func update() throws {
        let original = entry()
        let first = original.pauses[0]
        let edited = try moving(first.id, to: span(30, 60), in: original)
        #expect(edited.pauses[0].id == first.id)
        #expect(edited.pauses[0].endedAt == t(60))
        #expect(edited.pauses[0].kind == first.kind)
        #expect(edited.activeDuration == .minutes(70))
    }

    @Test("Deleting the second pause gives 1h 45m; an unknown id is refused")
    func remove() throws {
        let original = entry()
        let edited = try removing(original.pauses[1].id, from: original)
        #expect(edited.pauses.count == 1)
        #expect(edited.activeDuration == .minutes(105))
        #expect(throws: TimerError.pauseNotFound) { try removing(UUID(), from: original) }
        #expect(throws: TimerError.pauseNotFound) { try moving(UUID(), to: span(1, 2), in: original) }
    }

    @Test("Several changes are checked once, on the final list: moves that cross in between are accepted")
    func batchCheckedOnce() throws {
        let original = entry()
        var first = original.pauses[0]
        var second = original.pauses[1]
        // 10:30–10:45 → 10:55–11:05 overlaps the old 11:00–11:20 until that one moves to 11:05–11:15.
        first.startedAt = t(55)
        first.endedAt = t(65)
        second.startedAt = t(65)
        second.endedAt = t(75)
        let edited = try PauseEditing.applying(
            removed: [], changed: [first, second], added: [span(100, 110)], to: original)
        #expect(edited.pauses.map(\.startedAt) == [t(55), t(65), t(100)])
        #expect(edited.activeDuration == .minutes(90))
        #expect(throws: TimerError.invalidPause(.pausesOverlap)) {
            try PauseEditing.applying(removed: [], changed: [first], added: [], to: original)
        }
        #expect(throws: TimerError.pauseNotFound) {
            try PauseEditing.applying(removed: [UUID()], changed: [], added: [], to: original)
        }
    }

    @Test("Retiming to 10:35–12:00 clips the first pause to 10:35–10:45 and gives 55 min")
    func retime() throws {
        let edited = try PauseEditing.retiming(entry(), startedAt: t(35), endedAt: t(120))
        #expect(edited.pauses.map(\.startedAt) == [t(35), t(60)])
        #expect(edited.pauses.map(\.endedAt) == [t(45), t(80)])
        #expect(edited.activeDuration == .minutes(55))
    }

    @Test("Retiming drops pauses wholly outside the new span, and refuses an end before the start")
    func retimeDropsAndRefuses() throws {
        let edited = try PauseEditing.retiming(entry(), startedAt: t(50), endedAt: t(120))
        #expect(edited.pauses.map(\.startedAt) == [t(60)])
        #expect(edited.activeDuration == .minutes(50))
        #expect(throws: TimerError.invalidEntry(.endBeforeStart)) {
            try PauseEditing.retiming(entry(), startedAt: t(120), endedAt: t(60))
        }
    }

    @Test("An edit that would leave under a minute is refused")
    func tooShort() {
        // 10:00–10:02, fully active; a 70 s pause would leave 50 s.
        let short = TimeEntry(title: "Short", startedAt: tenAM, endedAt: t(2), activeDuration: .minutes(2))
        #expect(throws: TimerError.tooShort(minimum: .minutes(1))) {
            try adding(DateInterval(start: t(0.5), duration: 70), to: short)
        }
    }

    @Test("A lunch deduction survives adding, editing and deleting pauses")
    func deductionSurvives() throws {
        let deducted = entry(deduction: .minutes(45))
        let added = try adding(span(100, 110), to: deducted)
        #expect(added.activeDuration == .minutes(30))
        let moved = try moving(added.pauses[0].id, to: span(30, 50), in: added)
        #expect(moved.activeDuration == .minutes(25))
        let removed = try removing(moved.pauses[2].id, from: moved)
        #expect(removed.activeDuration == .minutes(35))
    }

    @Test("A v1 entry without pauses keeps its unplaced paused time when a pause is added")
    func v1Entry() throws {
        let v1 = TimeEntry(title: "Old", startedAt: tenAM, endedAt: t(120), activeDuration: .minutes(90))
        let edited = try adding(span(60, 70), to: v1)
        #expect(edited.activeDuration == .minutes(80))
    }
}

@Suite("PauseEditing: the current session")
struct PauseEditingSessionTests {
    private let running = ActiveSession(
        title: "Focus", firstStartedAt: tenAM, pauses: [Pause(startedAt: t(30), endedAt: t(45))])

    @Test("Add, move and delete a finished pause on a running session; the clock follows")
    func editRunning() throws {
        let added = try adding(span(50, 55), to: running, at: t(60))
        #expect(TimerRules.activeDuration(of: added, at: t(60)) == .minutes(40))
        let moved = try moving(added.pauses[1].id, to: span(50, 58), in: added, at: t(60))
        #expect(TimerRules.activeDuration(of: moved, at: t(60)) == .minutes(37))
        let removed = try removing(moved.pauses[0].id, from: moved, at: t(60))
        #expect(TimerRules.activeDuration(of: removed, at: t(60)) == .minutes(52))
    }

    @Test("A session's pause changes are checked once against now, on the final list")
    func batchOnSession() throws {
        let withTwo = try adding(span(50, 55), to: running, at: t(60))
        var first = withTwo.pauses[0]
        var second = withTwo.pauses[1]
        first.startedAt = t(48)
        first.endedAt = t(52)
        second.startedAt = t(52)
        second.endedAt = t(58)
        let edited = try PauseEditing.applying(
            removed: [], changed: [first, second], added: [], to: withTwo, at: t(60))
        #expect(TimerRules.activeDuration(of: edited, at: t(60)) == .minutes(50))
        #expect(throws: TimerError.invalidPause(.pauseOutsideSpan)) {
            try PauseEditing.applying(removed: [], changed: [], added: [span(58, 61)], to: withTwo, at: t(60))
        }
    }

    @Test("A pause ending after now is refused while running")
    func futurePause() {
        #expect(throws: TimerError.invalidPause(.pauseOutsideSpan)) {
            try adding(span(50, 70), to: running, at: t(60))
        }
    }

    @Test("A paused session's span ends at its open pause, which itself can't be edited")
    func pausedSession() throws {
        let paused = TimerRules.pause(running, at: t(50))
        #expect(throws: TimerError.invalidPause(.pauseOutsideSpan)) {
            try adding(span(48, 52), to: paused, at: t(90))
        }
        let added = try adding(span(46, 50), to: paused, at: t(90))
        #expect(added.pausedSince == t(50))
        #expect(added.pauses.count == 2)
    }
}
