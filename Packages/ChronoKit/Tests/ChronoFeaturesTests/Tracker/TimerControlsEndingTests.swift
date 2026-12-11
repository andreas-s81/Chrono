import ChronoCore
import Foundation
import Testing

@testable import ChronoFeatures

@Suite("TimerControls: logging with an earlier end (spec automation D6, D7)", .timeLimit(.minutes(1)))
@MainActor
struct TimerControlsEndingTests {
    @Test("Asked to log ending at 14:00, a session that ran on overnight asks about lunch for 08:00–14:00")
    func lunchForTheEarlierEnd() async throws {
        let lunch = [Pause(startedAt: december(7, 12), endedAt: december(7, 12, 45))]
        for (answer, minutes, pauses) in [(TimerQuestion.Answer.deduct, 315, lunch), (.keepFullTime, 360, [])] {
            let harness = try await TimerControlsHarness()
            let model = harness.model
            await model.start()
            harness.time.now = december(8, 7)

            await model.requestLog(endingAt: december(7, 14))

            let question = try #require(model.question)
            #expect(try #require(question.kind.lunch).worked == .hours(6))
            #expect(question.endingAt == december(7, 14))
            await model.answer(answer, to: question)
            let entry = try #require(try await harness.entries.first)
            #expect(entry.endedAt == december(7, 14))
            #expect(entry.activeDuration == .minutes(minutes))
            #expect(entry.pauses.map(\.startedAt) == pauses.map(\.startedAt))
            #expect(entry.pauses.map(\.endedAt) == pauses.map(\.endedAt))
            #expect(model.state == .idle)
        }
    }

    @Test("An earlier end that needs no lunch question logs at once")
    func noQuestion() async throws {
        let harness = try await TimerControlsHarness()
        await harness.model.start()
        harness.time.now = december(8, 7)

        await harness.model.requestLog(endingAt: december(7, 10))

        #expect(harness.model.question == nil)
        #expect(try await harness.entries.map(\.endedAt) == [december(7, 10)])
    }

    @Test("Cancel keeps the session running; an end before the start reports a failure")
    func cancelAndRefuse() async throws {
        let harness = try await TimerControlsHarness()
        await harness.model.start()
        harness.time.now = december(8, 7)
        await harness.model.requestLog(endingAt: december(7, 14))
        let question = try #require(harness.model.question)
        await harness.model.answer(.cancel, to: question)
        #expect(try await harness.session != nil)

        await harness.model.requestLog(endingAt: december(7, 7))
        #expect(harness.model.failure != nil)
        #expect(try await harness.entries.isEmpty)
    }
}
