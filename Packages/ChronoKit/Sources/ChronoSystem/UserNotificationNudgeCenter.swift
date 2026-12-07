import ChronoCore
import Foundation
import Synchronization
import UserNotifications

/// Nudge notification identifiers (spec automation D3, D5, D10; NFR MN4).
enum NudgeID {
    static let prefix = "chrono.nudge."
    static let morning = "chrono.nudge.morning"
    static let morningStart = "chrono.nudge.morning.start"
    static let morningNotToday = "chrono.nudge.morning.not-today"
    static let eveningPrefix = "chrono.nudge.evening."
    static let eveningCategory = "chrono.nudge.evening"
    static let eveningStop = "chrono.nudge.evening.stop"
    static let eveningKeep = "chrono.nudge.evening.keep"
    static let refusedPrefix = "chrono.nudge.refused."

    /// The evening nudge's identifier names its session, so the answer reaches only that one.
    static func evening(_ session: Date) -> String {
        eveningPrefix + String(session.timeIntervalSinceReferenceDate)
    }

    static func categories(wording: NudgeWording) -> [UNNotificationCategory] {
        let morning = UNNotificationCategory(
            identifier: morning,
            actions: [
                UNNotificationAction(identifier: morningStart, title: wording.morningStart, options: []),
                UNNotificationAction(identifier: morningNotToday, title: wording.morningNotToday, options: []),
            ], intentIdentifiers: [], options: [])
        // Dismissing the evening nudge is reported too, and counts as Keep Running (D5).
        let evening = UNNotificationCategory(
            identifier: eveningCategory,
            actions: [
                UNNotificationAction(identifier: eveningStop, title: wording.eveningStop, options: []),
                UNNotificationAction(identifier: eveningKeep, title: wording.eveningKeepRunning, options: []),
            ], intentIdentifiers: [], options: [.customDismissAction])
        return [morning, evening]
    }

    /// What a response means; `nil` for anything but an answer to a nudge.
    static func answer(actionIdentifier: String, requestIdentifier: String) -> NudgeAnswer? {
        if requestIdentifier == morning {
            switch actionIdentifier {
            case morningStart: return .morningStart
            case morningNotToday: return .morningNotToday
            default: return nil  // a click on the notification, or a dismissal: the day stays marked as shown
            }
        }
        guard requestIdentifier.hasPrefix(eveningPrefix),
            let seconds = TimeInterval(requestIdentifier.dropFirst(eveningPrefix.count))
        else { return nil }
        let session = Date(timeIntervalSinceReferenceDate: seconds)
        switch actionIdentifier {
        case eveningStop: return .eveningStop(session: session)
        case eveningKeep, UNNotificationDismissActionIdentifier: return .eveningKeepRunning(session: session)
        default: return nil
        }
    }
}

/// Takes the responses to notifications it owns; the reminder center hands them on (spec automation D14).
protocol NotificationResponder: Sendable {
    /// Whether the response was this responder's.
    func respond(actionIdentifier: String, requestIdentifier: String) -> Bool
}

/// `NudgeCenter` on macOS notifications (spec automation D3, D5, D10, D14).
public final class UserNotificationNudgeCenter: NudgeCenter, NotificationResponder {
    private let client: any NotificationClient
    private let wording: NudgeWording
    private let time: any TimeSource
    private let listeners = Mutex<[UUID: AsyncStream<NudgeAnswer>.Continuation]>([:])
    private let logger = LogCategory.automation.logger

    /// The app's nudge center. Call once, at launch, after the reminder center: it registers the nudge categories
    /// beside the reminder center's and takes its responses from that center, the one notification delegate.
    public static func system(
        wording: NudgeWording, time: any TimeSource, reminders: UserNotificationReminderCenter
    ) -> UserNotificationNudgeCenter {
        let nudges = UserNotificationNudgeCenter(client: SystemNotificationClient(), wording: wording, time: time)
        reminders.route(to: nudges)
        reminders.registerCategories(adding: NudgeID.categories(wording: wording))
        return nudges
    }

    init(client: any NotificationClient, wording: NudgeWording, time: any TimeSource) {
        self.client = client
        self.wording = wording
        self.time = time
    }

    public func showMorningNudge() async {
        await client.removeDelivered(prefix: NudgeID.morning)
        await add(NudgeID.morning, text: wording.morning, trigger: nil, category: NudgeID.morning)
    }

    public func withdrawMorningNudge() async {
        await client.removeDelivered(prefix: NudgeID.morning)
    }

    public func replaceEveningNudge(with nudge: PlannedNudge?) async {
        let planned = await client.pendingIdentifiers().filter { $0.hasPrefix(NudgeID.eveningPrefix) }
        client.removePending(planned)
        guard let nudge, await client.authorization() == .authorized else { return }
        let wait = nudge.fireAt.timeIntervalSince(time.now)
        guard wait > 0 else { return }
        await add(
            NudgeID.evening(nudge.session), text: wording.evening(nudge),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false),
            category: NudgeID.eveningCategory)
    }

    public func reportRefused(_ refusal: RefusedCommand) async {
        await add(NudgeID.refusedPrefix + UUID().uuidString, text: wording.refused(refusal), trigger: nil)
    }

    public func answers() -> AsyncStream<NudgeAnswer> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<NudgeAnswer>.makeStream()
        listeners.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            _ = self?.listeners.withLock { $0.removeValue(forKey: id) }
        }
        return stream
    }

    func respond(actionIdentifier: String, requestIdentifier: String) -> Bool {
        guard requestIdentifier.hasPrefix(NudgeID.prefix) else { return false }
        if let answer = NudgeID.answer(actionIdentifier: actionIdentifier, requestIdentifier: requestIdentifier) {
            for listener in listeners.withLock({ Array($0.values) }) { listener.yield(answer) }
        }
        return true
    }

    private func add(_ identifier: String, text: NudgeText, trigger: UNNotificationTrigger?, category: String? = nil)
        async
    {
        let content = UNMutableNotificationContent()
        content.title = text.title
        content.body = text.body
        content.sound = .default
        if let category { content.categoryIdentifier = category }
        do {
            try await client.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        } catch {
            logger.error("Showing a nudge failed: \(String(describing: error), privacy: .private)")
        }
    }
}
