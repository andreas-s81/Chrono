import ChronoCore
import Foundation
import Testing

/// Monday 7 December 2026 in Berlin.
private func today(_ hour: Int, _ minute: Int = 0) -> Date { monday(hour, minute) }
private func yesterday(_ hour: Int, _ minute: Int = 0) -> Date {
    today(hour, minute).addingTimeInterval(-86_400)
}

private let tag = UUID()

private func entry(_ title: String, _ start: Date, _ end: Date, tags: [UUID] = [], pauses: [Pause] = []) -> TimeEntry {
    ManualEntry.entry(
        title: title, startedAt: start, endedAt: end, tagIDs: tags, notes: nil, pauses: pauses)
}

@Suite("DayLog (spec tracker D1, D10, D11)")
struct DayLogTests {
    private let entries = [
        entry("Reading", today(9, 45), today(11, 30), tags: [tag]),
        entry("Sync", today(11, 30), today(12, 5)),
        entry("Design", today(13), today(14, 15), tags: [tag]),
        entry("Evening", today(18), today(18, 30)),
        entry("Yesterday", yesterday(9), yesterday(10), tags: [tag]),
    ]
    private let session = ActiveSession(title: "Refactoring", firstStartedAt: today(14, 18))

    @Test("Blocks run latest first, rows latest first, with subtotals")
    func blocks() {
        let rows = DayLog.rows(entries: entries, session: session, at: today(19), calendar: berlin)
        let sections = DayLog.sections(of: rows, filter: nil, calendar: berlin)

        #expect(sections.map(\.block) == [.evening, .afternoon, .morning])
        #expect(sections[1].rows.map(\.id).first == .session)
        #expect(sections[1].subtotal(at: today(15)) == .minutes(75 + 42))
        #expect(sections[2].rows.map(\.startedAt) == [today(11, 30), today(9, 45)])
        #expect(sections[2].subtotal(at: today(19)) == .minutes(140))
    }

    @Test("A tag filter keeps only its rows and drops empty blocks")
    func filter() {
        let rows = DayLog.rows(entries: entries, session: session, at: today(19), calendar: berlin)
        let sections = DayLog.sections(of: rows, filter: tag, calendar: berlin)

        #expect(sections.map(\.block) == [.afternoon, .morning])
        #expect(sections.flatMap(\.rows).count == 2)
        #expect(sections[0].subtotal(at: today(19)) == .minutes(75))
        #expect(DayLog.sections(of: rows, filter: UUID(), calendar: berlin).isEmpty)
    }

    @Test("A session that started yesterday is not part of today")
    func startedYesterday() {
        let old = ActiveSession(title: "Night", firstStartedAt: yesterday(23))
        let rows = DayLog.rows(entries: [], session: old, at: today(1), calendar: berlin)
        #expect(rows.isEmpty)
        #expect(DayBlock.of(today(11, 59), calendar: berlin) == .morning)
        #expect(DayBlock.of(today(12), calendar: berlin) == .afternoon)
        #expect(DayBlock.of(today(18), calendar: berlin) == .evening)
    }
}

@Suite("DayStats (spec tracker D1–D4)")
struct DayStatsTests {
    @Test("Logged, sessions, average and target")
    func tiles() {
        let entries = [entry("A", today(9), today(10)), entry("B", today(10), today(12))]
        let session = ActiveSession(title: "", firstStartedAt: today(13))
        let stats = DayStats.make(
            entries: entries, session: session, target: .hours(6), at: today(13, 30), calendar: berlin)

        #expect(stats.logged == .minutes(210))
        #expect(stats.sessionCount == 2)
        #expect(stats.averageSession == .minutes(90))
        #expect(stats.progress == 210.0 / 360.0)
        #expect(stats.remaining == .minutes(150))
        #expect(stats.paceDelta == nil)
        #expect(stats.dashes == (2, 4))
    }

    @Test("The pace compares with yesterday by the same time, cutting an entry and its pauses there")
    func pace() {
        let pause = Pause(startedAt: yesterday(9, 30), endedAt: yesterday(10), kind: .manual)
        let entries = [
            entry("Straddles", yesterday(9), yesterday(12), pauses: [pause]),
            entry("Later", yesterday(15), yesterday(16)),
            entry("Today", today(9), today(10, 8)),
        ]
        let stats = DayStats.make(entries: entries, session: nil, target: .zero, at: today(10, 30), calendar: berlin)

        // Yesterday by 10:30: 90 minutes of the first entry less its 30 minute pause.
        #expect(stats.paceDelta == .minutes(68 - 60))
        #expect(stats.progress == nil)
        #expect(stats.sessionCount == 1)
    }

    @Test("Dashes stay between 4 and 12; past the target the remainder is negative")
    func bounds() {
        let many = DayStats(logged: .hours(7), sessionCount: 20, target: .hours(6))
        #expect(many.dashes == (12, 12))
        #expect(many.remaining == .hours(-1))
        #expect(DayStats().averageSession == nil)
    }
}

@Suite("ManualEntry (spec tracker D15)")
struct ManualEntryTests {
    @Test("Defaults end at the last 5 minutes and stay inside today")
    func defaults() {
        let afternoon = ManualEntry.defaultSpan(at: today(14, 7).addingTimeInterval(30), calendar: berlin)
        #expect(afternoon.start == today(13, 35))
        #expect(afternoon.end == today(14, 5))
        let night = ManualEntry.defaultSpan(at: today(0, 12), calendar: berlin)
        #expect(night.start == today(0))
        #expect(night.end == today(0, 10))
        let midnight = ManualEntry.defaultSpan(at: today(0, 3).addingTimeInterval(20), calendar: berlin)
        #expect(midnight.start == today(0))
        #expect(midnight.end == today(0, 3))
    }

    @Test("It must end after it starts, not in the future, and last a minute")
    func problems() {
        let now = today(12)
        func problem(_ start: Date, _ end: Date, pauses: [Pause] = []) -> ManualEntryProblem? {
            ManualEntry.problem(startedAt: start, endedAt: end, pauses: pauses, at: now)
        }

        #expect(problem(today(9), today(10, 30)) == nil)
        #expect(problem(today(10), today(10)) == .endNotAfterStart)
        #expect(problem(today(11), today(10)) == .endNotAfterStart)
        #expect(problem(today(11), today(12, 1)) == .inFuture)
        #expect(problem(today(11), today(11).addingTimeInterval(59)) == .tooShort)
        let pause = Pause(startedAt: today(10), endedAt: today(11), kind: .manual)
        #expect(problem(today(10), today(11), pauses: [pause]) == .tooShort)
        #expect(entry("A", today(9), today(11), pauses: [pause]).activeDuration == .hours(1))
    }
}
