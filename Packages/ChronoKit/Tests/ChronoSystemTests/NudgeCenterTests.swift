import ChronoCore
import Foundation
import Testing
import UserNotifications

@testable import ChronoSystem

private let now = Date(timeIntervalSince1970: 1_796_461_200)
private let session = now.addingTimeInterval(-9 * 60 * 60 + 0.25)

private let wording = NudgeWording(
    morning: NudgeText(title: "Morning", body: "Start?"), morningStart: "Start", morningNotToday: "Not Today",
    evening: { NudgeText(title: $0.title, body: "\($0.activeAtFire.components.seconds)") }, eveningStop: "Stop",
    eveningKeepRunning: "Keep Running", refused: { NudgeText(title: "Refused", body: String(describing: $0)) })

private func nudge(after seconds: TimeInterval) -> PlannedNudge {
    PlannedNudge(session: session, fireAt: now.addingTimeInterval(seconds), title: "Work", activeAtFire: .hours(9))
}

@Suite("Nudge center (spec automation D3, D5, D10, D14)")
struct NudgeCenterTests {
    private let client = RecordingClient()
    private var center: UserNotificationNudgeCenter {
        UserNotificationNudgeCenter(client: client, wording: wording, time: FixedTimeSource(now))
    }

    @Test("The morning nudge is shown at once in its category and withdrawn by prefix")
    func morning() async {
        await center.showMorningNudge()
        let shown = client.state.withLock(\.requests)
        #expect(shown.map(\.identifier) == [NudgeID.morning])
        #expect(shown.map(\.category) == [NudgeID.morning])
        #expect(shown.map(\.interval) == [nil])
        await center.withdrawMorningNudge()
        #expect(client.state.withLock(\.removedDelivered).last == NudgeID.morning)
    }

    @Test("The evening nudge is scheduled ahead, replaced, cancelled, and skipped when past or not allowed")
    func evening() async {
        await center.replaceEveningNudge(with: nudge(after: 600))
        await center.replaceEveningNudge(with: nudge(after: 1_200))
        let planned = client.state.withLock(\.requests)
        #expect(planned.map(\.interval) == [1_200])
        #expect(planned.map(\.identifier) == [NudgeID.evening(session)])
        #expect(planned.map(\.body) == ["32400"])
        await center.replaceEveningNudge(with: nil)
        #expect(client.identifiers.isEmpty)
        await center.replaceEveningNudge(with: nudge(after: -1))
        #expect(client.identifiers.isEmpty)
        client.state.withLock { $0.authorization = .denied }
        await center.replaceEveningNudge(with: nudge(after: 600))
        #expect(client.identifiers.isEmpty)
    }

    @Test("Responses map to answers; the evening nudge's names its session exactly")
    func answers() {
        func answer(_ action: String, _ request: String) -> NudgeAnswer? {
            NudgeID.answer(actionIdentifier: action, requestIdentifier: request)
        }
        #expect(answer(NudgeID.morningStart, NudgeID.morning) == .morningStart)
        #expect(answer(NudgeID.morningNotToday, NudgeID.morning) == .morningNotToday)
        #expect(answer(UNNotificationDismissActionIdentifier, NudgeID.morning) == nil)
        let evening = NudgeID.evening(session)
        #expect(answer(NudgeID.eveningStop, evening) == .eveningStop(session: session))
        #expect(answer(NudgeID.eveningKeep, evening) == .eveningKeepRunning(session: session))
        #expect(answer(UNNotificationDismissActionIdentifier, evening) == .eveningKeepRunning(session: session))
        #expect(answer(UNNotificationDefaultActionIdentifier, evening) == nil)
        #expect(answer(NudgeID.eveningStop, "chrono.idle.123") == nil)
    }

    @Test("The reminder center passes nudge responses on and keeps the idle ones")
    func routing() async {
        let reminders = UserNotificationReminderCenter(
            client: client,
            wording: ReminderWording(
                breakReminder: { _ in ReminderText(title: "", body: "") },
                idlePrompt: { _ in ReminderText(title: "", body: "") }, actionTitle: { _ in "" }),
            time: FixedTimeSource(now))
        let nudges = center
        reminders.route(to: nudges)
        var answers = nudges.answers().makeAsyncIterator()
        var idle = reminders.idleAnswers().makeAsyncIterator()
        reminders.handle(actionIdentifier: NudgeID.morningStart, requestIdentifier: NudgeID.morning)
        #expect(await answers.next() == .morningStart)
        let prompt = UUID()
        reminders.handle(
            actionIdentifier: ReminderID.split, requestIdentifier: ReminderID.idlePrefix + prompt.uuidString)
        #expect(await idle.next() == IdleAnswer(promptID: prompt, choice: .split))
    }

    @Test("A refused command is reported at once")
    func refused() async {
        await center.reportRefused(.url(.titleTooLong))
        let shown = client.state.withLock(\.requests)
        #expect(shown.count == 1)
        #expect(shown.first?.identifier.hasPrefix(NudgeID.refusedPrefix) == true)
        #expect(shown.first?.interval == nil)
    }
}
