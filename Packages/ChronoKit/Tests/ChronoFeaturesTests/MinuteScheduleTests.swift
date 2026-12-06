import ChronoCore
import Foundation
import SwiftUI
import Testing

@testable import ChronoFeatures

@Suite("Minute ticks only while something moves (NFR AR7)")
@MainActor
struct MinuteScheduleTests {
    @Test("Inactive, the schedule has one entry and then none")
    func inactive() {
        let start = december(7, 9).addingTimeInterval(17)
        let entries = Array(MinuteSchedule(isActive: false).entries(from: start, mode: .normal).prefix(3))
        #expect(entries == [start])
    }

    @Test("Active, it ticks once a minute like .everyMinute")
    func active() {
        let start = december(7, 9).addingTimeInterval(17)
        let entries = Array(MinuteSchedule(isActive: true).entries(from: start, mode: .normal).prefix(3))
        let expected = Array(EveryMinuteTimelineSchedule().entries(from: start, mode: .normal).prefix(3))
        #expect(entries == expected)
        #expect(entries.count == 3)
    }

    @Test("The timeline moves with time on today or with a running session, and not on another idle week")
    func timelineMovesWithTime() async throws {
        let harness = try await TimelineHarness()
        let model = harness.model
        #expect(model.movesWithTime)
        model.move(by: -1)
        #expect(!model.movesWithTime)
        _ = try await harness.timerHarness.timer.start(SessionDraft(title: "Now"))
        let running = Task { await harness.controls.run() }
        defer { running.cancel() }
        await eventually { harness.controls.isRunning }
        #expect(model.movesWithTime)
    }
}
