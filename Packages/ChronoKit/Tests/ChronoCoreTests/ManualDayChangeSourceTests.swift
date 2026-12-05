import ChronoCore
import Testing

@Suite("ManualDayChangeSource", .timeLimit(.minutes(1)))
struct ManualDayChangeSourceTests {
    @Test("send() reaches every current subscriber")
    func reachesEverySubscriber() async {
        let source = ManualDayChangeSource()
        var first = source.dayChanges().makeAsyncIterator()
        var second = source.dayChanges().makeAsyncIterator()

        source.send()

        #expect(await first.next() != nil)
        #expect(await second.next() != nil)
        #expect(source.subscriberCount == 2)
    }

    @Test("A cancelled subscription is removed")
    func cancelledSubscriptionIsRemoved() async {
        let source = ManualDayChangeSource()
        let task = Task {
            for await _ in source.dayChanges() {}
        }
        while source.subscriberCount == 0 { await Task.yield() }
        task.cancel()
        await task.value
        #expect(source.subscriberCount == 0)
    }
}
