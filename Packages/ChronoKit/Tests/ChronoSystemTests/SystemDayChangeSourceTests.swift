import ChronoSystem
import Foundation
import Testing

@Suite("SystemDayChangeSource", .timeLimit(.minutes(1)))
struct SystemDayChangeSourceTests {
    @Test("Emits once per day change and once per time-zone change")
    func emitsForBothNotifications() async throws {
        let center = NotificationCenter()
        let source = SystemDayChangeSource(center: center)
        var changes = source.dayChanges().makeAsyncIterator()

        center.post(name: .NSCalendarDayChanged, object: nil)
        #expect(await changes.next() != nil)
        center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        #expect(await changes.next() != nil)
    }

    @Test("Unrelated notifications are ignored")
    func ignoresOthers() async throws {
        let center = NotificationCenter()
        let source = SystemDayChangeSource(center: center)
        var changes = source.dayChanges().makeAsyncIterator()

        center.post(name: Notification.Name("unrelated"), object: nil)
        center.post(name: .NSCalendarDayChanged, object: nil)
        #expect(await changes.next() != nil)
        #expect(source.observationCount == 1)
    }

    @Test("Cancelling the stream stops observing")
    func cancellationCleansUp() async throws {
        let center = NotificationCenter()
        let source = SystemDayChangeSource(center: center)
        let task = Task {
            for await _ in source.dayChanges() {}
        }
        while source.observationCount == 0 { await Task.yield() }
        task.cancel()
        await task.value
        #expect(source.observationCount == 0)
    }
}
