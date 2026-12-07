import AppKit
import ChronoCore
import Foundation
import Synchronization
import Testing
import UserNotifications

@testable import ChronoSystem

/// What a request carried; the request itself isn't `Sendable`.
struct Recorded: Sendable {
    let identifier: String
    let title: String
    let body: String
    let category: String
    let interval: TimeInterval?
}

/// A notification system in memory.
final class RecordingClient: NotificationClient {
    struct State {
        var authorization = ReminderAuthorization.authorized
        var requests: [Recorded] = []
        var asked = 0
        var removedDelivered: [String] = []
        var refusesAdds = false
    }

    let state = Mutex(State())

    func authorization() async -> ReminderAuthorization { state.withLock(\.authorization) }

    func requestAuthorization() async throws -> Bool {
        state.withLock {
            $0.asked += 1
            $0.authorization = .authorized
        }
        return true
    }

    func add(_ request: UNNotificationRequest) async throws {
        if state.withLock(\.refusesAdds) { throw CocoaError(.featureUnsupported) }
        let recorded = Recorded(
            identifier: request.identifier, title: request.content.title, body: request.content.body,
            category: request.content.categoryIdentifier,
            interval: (request.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval)
        state.withLock { $0.requests.append(recorded) }
    }

    func pendingIdentifiers() async -> [String] { identifiers }

    func removePending(_ identifiers: [String]) {
        state.withLock { $0.requests.removeAll { identifiers.contains($0.identifier) } }
    }

    func removeDelivered(prefix: String) async {
        state.withLock { $0.removedDelivered.append(prefix) }
    }

    var identifiers: [String] { state.withLock { $0.requests.map(\.identifier) } }
}

private let now = Date(timeIntervalSince1970: 1_796_461_200)

private let wording = ReminderWording(
    breakReminder: { ReminderText(title: "Break", body: "\($0.work.components.seconds)") },
    idlePrompt: { ReminderText(title: "Back", body: "\($0.period.duration.components.seconds)") },
    actionTitle: { String(describing: $0) })

private func reminder(_ index: Int, after seconds: TimeInterval) -> PlannedReminder {
    PlannedReminder(
        id: ReminderPlanner.identifierPrefix + String(index), fireAt: now.addingTimeInterval(seconds),
        cycle: BreakCycle(work: .minutes(50), rest: .minutes(10)))
}

@Suite("Reminder center (spec schedule D11, D13, D14)")
struct ReminderCenterTests {
    private let client = RecordingClient()
    private var center: UserNotificationReminderCenter {
        UserNotificationReminderCenter(client: client, wording: wording, time: FixedTimeSource(now))
    }

    @Test("A plan replaces the break reminders with time-interval requests, skipping past ones")
    func planning() async throws {
        await center.replacePlanned(with: [reminder(1, after: -5), reminder(2, after: 600)])
        await center.replacePlanned(with: [reminder(3, after: 3_000)])

        #expect(client.identifiers == ["chrono.break.3"])
        let request = try #require(client.state.withLock { $0.requests.first })
        #expect(request.title == "Break")
        #expect(request.body == "3000")
        #expect(request.interval == 3_000)
        await center.replacePlanned(with: [])
        #expect(client.identifiers.isEmpty)
    }

    @Test("Without permission nothing is scheduled; permission is asked once")
    func permission() async {
        client.state.withLock { $0.authorization = .notDetermined }
        let center = center
        await center.replacePlanned(with: [reminder(1, after: 60)])
        #expect(client.identifiers.isEmpty)
        #expect(await center.authorization() == .notDetermined)

        #expect(await center.requestAuthorization() == .authorized)
        #expect(await center.requestAuthorization() == .authorized)
        #expect(client.state.withLock(\.asked) == 1)
    }

    @Test("The idle question carries its id and actions, and is withdrawn without touching reminders")
    func idlePrompt() async throws {
        let center = center
        let prompt = IdlePrompt(period: IdlePeriod(start: now, end: now.addingTimeInterval(60)))
        await center.replacePlanned(with: [reminder(1, after: 60)])
        await center.showIdlePrompt(prompt)

        let request = try #require(client.state.withLock { $0.requests.last })
        #expect(request.identifier == "chrono.idle.\(prompt.id.uuidString)")
        #expect(request.category == "chrono.idle")
        #expect(request.interval == nil)
        await center.withdrawIdlePrompt()
        #expect(client.identifiers == ["chrono.break.1"])
        #expect(client.state.withLock(\.removedDelivered).allSatisfy { $0 == "chrono.idle." })

        client.state.withLock { $0.refusesAdds = true }
        await center.showIdlePrompt(prompt)
        #expect(client.identifiers == ["chrono.break.1"])
    }

    @Test("Responses map to choices; dismissing keeps, a plain click decides nothing")
    func responses() {
        let id = UUID()
        let request = "chrono.idle.\(id.uuidString)"
        func choice(_ action: String) -> IdleChoice? {
            ReminderID.answer(actionIdentifier: action, requestIdentifier: request)?.choice
        }

        for expected in IdleChoice.allCases {
            #expect(choice(ReminderID.action(for: expected)) == expected)
        }
        #expect(choice(UNNotificationDismissActionIdentifier) == .keep)
        #expect(choice(UNNotificationDefaultActionIdentifier) == nil)
        #expect(ReminderID.answer(actionIdentifier: ReminderID.keep, requestIdentifier: "chrono.break.1") == nil)
        let categories = ReminderID.categories(wording: wording)
        #expect(categories.map(\.identifier) == [ReminderID.idleCategory, ReminderID.overnightCategory])
        #expect(
            categories.map { $0.actions.map(\.title) } == [
                ["keep", "removeIdle", "split"], ["stop", "keep", "removeIdle", "split"],
            ])
        #expect(categories.allSatisfy { $0.options.contains(.customDismissAction) })
    }

    @Test("Answers reach every listener until it stops")
    func answers() async {
        let center = center
        var answers = center.idleAnswers().makeAsyncIterator()
        let answer = IdleAnswer(promptID: UUID(), choice: .split)
        center.deliver(answer)

        #expect(await answers.next() == answer)
    }
}

@Suite("Idle source (spec schedule D10)")
struct SystemIdleSourceTests {
    private let notifications = NotificationCenter()

    @Test("The idle time is the reading, never negative")
    func idle() {
        let source = SystemIdleSource(
            time: FixedTimeSource(now), center: notifications, readIdle: { 90 })
        let broken = SystemIdleSource(time: FixedTimeSource(now), center: notifications, readIdle: { -1 })

        #expect(source.secondsSinceLastInput() == .seconds(90))
        #expect(broken.secondsSinceLastInput() == .zero)
        #expect(SystemIdleSource(time: FixedTimeSource(now)).secondsSinceLastInput() >= .zero)
    }

    @Test("Sleep and wake arrive with the time, and the observers go with the stream")
    func sleep() async {
        let source = SystemIdleSource(time: FixedTimeSource(now), center: notifications, readIdle: { 0 })
        let listening = Task { () -> [SleepEvent] in
            var events: [SleepEvent] = []
            for await event in source.sleepEvents() {
                events.append(event)
                if events.count == 2 { break }
            }
            return events
        }
        while source.observationCount == 0 { await Task.yield() }
        notifications.post(name: NSWorkspace.willSleepNotification, object: nil)
        notifications.post(name: NSWorkspace.didWakeNotification, object: nil)

        #expect(await listening.value == [.willSleep(now), .didWake(now)])
        while source.observationCount > 0 { await Task.yield() }
    }
}
