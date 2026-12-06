import ChronoCore
import Foundation
import Testing

private func rows(_ entries: [TimeEntry]) -> [LogRow] { entries.map(LogRow.entry) }

private func blocks(_ entries: [TimeEntry], on day: Int, at now: Date = dec(31, 0)) -> [TimelineBlock] {
    TimelineLayout.blocks(of: rows(entries), on: decDay(day), at: now, calendar: berlin)
}

@Suite("TimelineLayout (spec timeline D1, D6, D7)")
struct TimelineLayoutTests {
    @Test("A block sits at its wall-clock hours, and pauses are gaps")
    func hours() throws {
        let entry = timelineEntry(
            "Design", dec(7, 8, 30), dec(7, 11, 30),
            pauses: [Pause(startedAt: dec(7, 10), endedAt: dec(7, 10, 15))])

        let block = try #require(blocks([entry], on: 7).first)

        #expect(block.startHour == 8.5)
        #expect(block.endHour == 11.5)
        #expect(block.gaps == [10.0...10.25])
        #expect(!block.continuesBefore && !block.continuesAfter)
        #expect(blocks([entry], on: 8).isEmpty)
    }

    @Test("Across midnight a block is cut and continues, gaps with it")
    func midnight() throws {
        let entry = timelineEntry(
            "Night", dec(7, 23), dec(8, 1, 30), pauses: [Pause(startedAt: dec(7, 23, 45), endedAt: dec(8, 0, 15))])

        let first = try #require(blocks([entry], on: 7).first)
        let second = try #require(blocks([entry], on: 8).first)

        #expect(first.startHour == 23 && first.endHour == 24)
        #expect(first.gaps == [23.75...24])
        #expect(first.continuesAfter && !first.continuesBefore)
        #expect(second.startHour == 0 && second.endHour == 1.5)
        #expect(second.gaps == [0...0.25])
        #expect(second.continuesBefore && !second.continuesAfter)
    }

    @Test("An entry that only ends at midnight stays out of the next day")
    func endsAtMidnight() {
        let entry = timelineEntry("Late", dec(7, 22), dec(8, 0))
        #expect(blocks([entry], on: 7).count == 1)
        #expect(blocks([entry], on: 8).isEmpty)
    }

    @Test("Overlapping blocks share the width; touching ones don't; a chain reuses a free lane")
    func lanes() {
        let a = timelineEntry("a", dec(7, 9), dec(7, 11))
        let b = timelineEntry("b", dec(7, 10), dec(7, 12))
        let c = timelineEntry("c", dec(7, 11), dec(7, 13))
        let d = timelineEntry("d", dec(7, 13), dec(7, 14))

        let laid = blocks([d, c, b, a], on: 7)
        let placed = Dictionary(uniqueKeysWithValues: laid.map { ($0.row.id, [$0.lane, $0.laneCount]) })

        #expect(placed[.entry(a.id)] == [0, 2])
        #expect(placed[.entry(b.id)] == [1, 2])
        #expect(placed[.entry(c.id)] == [0, 2])
        #expect(placed[.entry(d.id)] == [0, 1])
        #expect(laid.map(\.row.startedAt) == [dec(7, 9), dec(7, 10), dec(7, 11), dec(7, 13)])
    }

    @Test("Nested blocks need as many lanes as run at once")
    func nested() {
        let entries = [
            timelineEntry("all", dec(7, 9), dec(7, 17)),
            timelineEntry("inner", dec(7, 10), dec(7, 12)),
            timelineEntry("innermost", dec(7, 10, 30), dec(7, 11)),
        ]
        #expect(blocks(entries, on: 7).map(\.laneCount) == [3, 3, 3])
        #expect(Set(blocks(entries, on: 7).map(\.lane)) == [0, 1, 2])
    }

    @Test("Overlap names intersecting entries only, also across days")
    func overlaps() {
        let a = timelineEntry("a", dec(7, 23), dec(8, 2))
        let b = timelineEntry("b", dec(8, 1), dec(8, 3))
        let c = timelineEntry("c", dec(8, 3), dec(8, 4))
        let all = rows([a, b, c])

        #expect(TimelineLayout.overlapping(.entry(a.id), in: all, at: dec(31, 0)).map(\.id) == [.entry(b.id)])
        #expect(TimelineLayout.overlapping(.entry(c.id), in: all, at: dec(31, 0)).isEmpty)
        #expect(TimelineLayout.overlapping(.session, in: all, at: dec(31, 0)).isEmpty)
    }

    @Test("The running session reaches now, a paused one ends where it was paused")
    func session() throws {
        let running = ActiveSession(title: "", firstStartedAt: dec(7, 9))
        var paused = running
        paused.pausedSince = dec(7, 10)

        let live = try #require(
            TimelineLayout.blocks(of: [.session(running)], on: decDay(7), at: dec(7, 11, 30), calendar: berlin).first)
        let held = try #require(
            TimelineLayout.blocks(of: [.session(paused)], on: decDay(7), at: dec(7, 11, 30), calendar: berlin).first)

        #expect(live.endHour == 11.5)
        #expect(held.endHour == 10)
    }

    @Test("A session started this instant still has a block")
    func justStarted() {
        let session = ActiveSession(title: "", firstStartedAt: dec(7, 9))
        let laid = TimelineLayout.blocks(of: [.session(session)], on: decDay(7), at: dec(7, 9), calendar: berlin)
        #expect(laid.count == 1)
    }
}
