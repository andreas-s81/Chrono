import ChronoCore
import Foundation
import Testing

/// All times are whole milliseconds after this instant, so the test's own bookkeeping is exact integer arithmetic.
private let origin = Date(timeIntervalSince1970: 1_800_000_000)
private func date(_ milliseconds: Int64) -> Date { origin.addingTimeInterval(Double(milliseconds) / 1_000) }

/// What the test expects, tracked without `TimerRules`: the running total and the paused stretches.
private struct Expected {
    var activeMilliseconds: Int64 = 0
    var runningSince: Int64? = 0
    var pauses: [(start: Int64, end: Int64, kind: PauseKind)] = []
    var pausedSince: Int64?
}

/// One random sequence: start at 0, then 1–40 steps of pause/resume or remove-idle, then commit.
private func runSequence(seed: UInt64) throws {
    var random = SeededGenerator(seed: seed)
    var session = TimerRules.start(SessionDraft(title: "Drift"), at: origin)
    var expected = Expected()
    var now: Int64 = 0

    for _ in 0..<Int.random(in: 1...40, using: &random) {
        now += step(using: &random)
        if let since = expected.runningSince, Bool.random(using: &random) {
            // Remove idle time from a random point in the current running stretch (or before it: clamped).
            let idleStart = max(since, now - Int64.random(in: 0...(now - since + 1_000), using: &random))
            session = try TimerRules.removeIdle(from: date(idleStart), of: session, at: date(now))
            expected.activeMilliseconds += idleStart - since
            if now > idleStart { expected.pauses.append((idleStart, now, .idle)) }
            expected.runningSince = now
        } else if let since = expected.runningSince {
            session = TimerRules.pause(session, at: date(now))
            expected.activeMilliseconds += now - since
            expected.runningSince = nil
            expected.pausedSince = now
        } else if let since = expected.pausedSince {
            session = TimerRules.resume(session, at: date(now))
            if now > since { expected.pauses.append((since, now, .manual)) }
            expected.runningSince = now
            expected.pausedSince = nil
        }
    }
    now += step(using: &random)
    if let since = expected.runningSince { expected.activeMilliseconds += now - since }
    try check(session, committedAt: now, against: expected, seed: seed)
}

/// 1 ms to 3 days, spread over three orders of magnitude so short and long stretches both occur.
private func step(using random: inout SeededGenerator) -> Int64 {
    switch Int.random(in: 0..<3, using: &random) {
    case 0: Int64.random(in: 1...1_000, using: &random)
    case 1: Int64.random(in: 1_000...3_600_000, using: &random)
    default: Int64.random(in: 3_600_000...259_200_000, using: &random)
    }
}

private func check(_ session: ActiveSession, committedAt now: Int64, against expected: Expected, seed: UInt64) throws {
    let wholeSeconds = expected.activeMilliseconds / 1_000
    guard wholeSeconds >= 60 else {
        #expect(throws: TimerError.tooShort(minimum: .minutes(1)), "seed \(seed)") {
            try TimerRules.entry(of: session, at: date(now))
        }
        return
    }
    let entry = try TimerRules.entry(of: session, at: date(now))
    #expect(entry.activeDuration == .seconds(wholeSeconds), "seed \(seed)")
    #expect(entry.pauses.map(\.startedAt) == expected.pauses.map { date($0.start) }, "seed \(seed)")
    #expect(entry.pauses.map(\.endedAt) == expected.pauses.map { date($0.end) }, "seed \(seed)")
    #expect(entry.pauses.map(\.kind) == expected.pauses.map(\.kind), "seed \(seed)")
    #expect(entry.activeDuration <= entry.span - entry.pauses.totalDuration, "seed \(seed)")
    #expect(try entry.validated() == entry, "seed \(seed)")
}

@Suite("TimerRules: drift")
struct TimerDriftTests {
    @Test("1,000 seeded random sequences commit exactly the running time, with every pause in order")
    func randomSequences() throws {
        for seed in UInt64(1)...1_000 {
            try runSequence(seed: seed)
        }
    }

    @Test("Criterion 3: 1,000 cycles of 1.4 s running and 0.3 s paused give 1,000 pauses and 1,400 s")
    func thousandCycles() throws {
        var session = TimerRules.start(SessionDraft(title: "Cycles"), at: origin)
        var now: Int64 = 0
        for _ in 0..<1_000 {
            now += 1_400
            session = TimerRules.pause(session, at: date(now))
            now += 300
            session = TimerRules.resume(session, at: date(now))
        }
        let entry = try TimerRules.entry(of: session, at: date(now))
        #expect(entry.pauses.count == 1_000)
        #expect(entry.activeDuration == .seconds(1_400))
    }
}
