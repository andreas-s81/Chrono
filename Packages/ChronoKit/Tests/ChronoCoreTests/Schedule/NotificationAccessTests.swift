import ChronoCore
import Foundation
import Testing

@Suite("NotificationAccess (spec schedule D14, automation D4)", .timeLimit(.minutes(1)))
struct NotificationAccessTests {
    @Test("Reading publishes nothing the first time; a request that is granted publishes once")
    func request() async {
        let center = FakeReminderCenter()
        let access = NotificationAccess(center: center)
        var updates = await access.updates().makeAsyncIterator()
        #expect(await access.refresh() == .notDetermined)
        #expect(await access.request() == .authorized)
        #expect(await access.request() == .authorized)
        #expect(center.requestCount == 2, "the center only shows macOS's prompt while undetermined")
        #expect(await updates.next() == .authorized)
    }

    @Test("A change in System Settings is seen on the next refresh, by every listener")
    func systemSettings() async {
        let center = FakeReminderCenter(authorization: .denied)
        let access = NotificationAccess(center: center)
        var first = await access.updates().makeAsyncIterator()
        var second = await access.updates().makeAsyncIterator()
        await access.refresh()
        center.setAuthorization(.authorized)
        await access.refresh()
        #expect(await first.next() == .authorized)
        #expect(await second.next() == .authorized)
        center.setAuthorization(.denied)
        await access.refresh()
        #expect(await first.next() == .denied)
    }

    @Test("A closed stream stops listening")
    func unsubscribes() async {
        let access = NotificationAccess(center: FakeReminderCenter())
        var updates: AsyncStream<ReminderAuthorization>? = await access.updates()
        #expect(await access.subscriberCount == 1)
        updates = nil
        _ = updates
        await eventually { await access.subscriberCount == 0 }
    }
}
