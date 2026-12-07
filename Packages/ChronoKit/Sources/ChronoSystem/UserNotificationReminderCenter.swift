import ChronoCore
import Foundation
import Synchronization
import UserNotifications

/// Notification identifiers (spec schedule "Code Style", NFR MN4).
enum ReminderID {
    static let idlePrefix = "chrono.idle."
    static let idleCategory = "chrono.idle"
    /// The question after a night away, with Stop first (spec automation D6).
    static let overnightCategory = "chrono.idle.overnight"
    static let keep = "chrono.idle.keep"
    static let remove = "chrono.idle.remove"
    static let split = "chrono.idle.split"
    static let stop = "chrono.idle.stop"

    static func action(for choice: IdleChoice) -> String {
        switch choice {
        case .keep: keep
        case .removeIdle: remove
        case .split: split
        case .stop: stop
        }
    }

    static func category(for prompt: IdlePrompt) -> String {
        prompt.offersStop ? overnightCategory : idleCategory
    }

    /// The idle question's two sets of actions. Dismissing it is reported too, and counts as Keep (D11).
    static func categories(wording: ReminderWording) -> [UNNotificationCategory] {
        [(idleCategory, false), (overnightCategory, true)].map { identifier, offersStop in
            let choices = IdlePrompt(period: IdlePeriod(start: .distantPast, end: .distantPast), offersStop: offersStop)
                .choices
            let actions = choices.map { choice in
                UNNotificationAction(identifier: action(for: choice), title: wording.actionTitle(choice), options: [])
            }
            return UNNotificationCategory(
                identifier: identifier, actions: actions, intentIdentifiers: [], options: [.customDismissAction])
        }
    }

    /// What a response to a notification means; `nil` for anything but an answer to the idle question.
    static func answer(actionIdentifier: String, requestIdentifier: String) -> IdleAnswer? {
        guard requestIdentifier.hasPrefix(idlePrefix),
            let prompt = UUID(uuidString: String(requestIdentifier.dropFirst(idlePrefix.count)))
        else { return nil }
        let choice: IdleChoice? =
            switch actionIdentifier {
            case remove: .removeIdle
            case split: .split
            case stop: .stop
            case keep, UNNotificationDismissActionIdentifier: .keep
            default: nil  // a click on the notification itself: the window's alert asks
            }
        return choice.map { IdleAnswer(promptID: prompt, choice: $0) }
    }
}

/// `ReminderCenter` on macOS notifications (spec schedule D11, D13, D14).
public final class UserNotificationReminderCenter: NSObject, ReminderCenter {
    private let client: any NotificationClient
    private let wording: ReminderWording
    private let time: any TimeSource
    private let listeners = Mutex<[UUID: AsyncStream<IdleAnswer>.Continuation]>([:])
    /// Other centers whose responses arrive through this one, the only delegate (spec automation D14).
    private let responders = Mutex<[any NotificationResponder]>([])
    private let logger = LogCategory.schedule.logger

    /// The app's reminder center. Call once, at launch: it takes over the notification delegate so answers given
    /// while Chrono is in the background arrive. Only works inside the app bundle.
    public static func system(wording: ReminderWording, time: any TimeSource) -> UserNotificationReminderCenter {
        let reminders = UserNotificationReminderCenter(
            client: SystemNotificationClient(), wording: wording, time: time)
        let center = UNUserNotificationCenter.current()
        center.delegate = reminders
        center.setNotificationCategories(Set(ReminderID.categories(wording: wording)))
        return reminders
    }

    init(client: any NotificationClient, wording: ReminderWording, time: any TimeSource) {
        self.client = client
        self.wording = wording
        self.time = time
    }

    public func authorization() async -> ReminderAuthorization {
        await client.authorization()
    }

    public func requestAuthorization() async -> ReminderAuthorization {
        if await client.authorization() == .notDetermined {
            do {
                _ = try await client.requestAuthorization()
            } catch {
                logger.error("Asking for notifications failed: \(String(describing: error), privacy: .private)")
            }
        }
        return await client.authorization()
    }

    public func replacePlanned(with reminders: [PlannedReminder]) async {
        let planned = await client.pendingIdentifiers().filter { $0.hasPrefix(ReminderPlanner.identifierPrefix) }
        client.removePending(planned)
        guard await client.authorization() == .authorized else { return }
        for reminder in reminders {
            let wait = reminder.fireAt.timeIntervalSince(time.now)
            guard wait > 0 else { continue }
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)
            await add(reminder.id, text: wording.breakReminder(reminder.rhythm), trigger: trigger)
        }
    }

    public func showIdlePrompt(_ prompt: IdlePrompt) async {
        await client.removeDelivered(prefix: ReminderID.idlePrefix)
        await add(
            ReminderID.idlePrefix + prompt.id.uuidString, text: wording.idlePrompt(prompt), trigger: nil,
            category: ReminderID.category(for: prompt))
    }

    public func withdrawIdlePrompt() async {
        let waiting = await client.pendingIdentifiers().filter { $0.hasPrefix(ReminderID.idlePrefix) }
        client.removePending(waiting)
        await client.removeDelivered(prefix: ReminderID.idlePrefix)
    }

    public func idleAnswers() -> AsyncStream<IdleAnswer> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<IdleAnswer>.makeStream()
        listeners.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            _ = self?.listeners.withLock { $0.removeValue(forKey: id) }
        }
        return stream
    }

    /// Passes responses that aren't the idle question's to `responder`.
    func route(to responder: any NotificationResponder) {
        responders.withLock { $0.append(responder) }
    }

    /// Registers `categories` beside the idle question's: `setNotificationCategories` replaces the whole set. Only
    /// works inside the app bundle.
    func registerCategories(adding categories: [UNNotificationCategory]) {
        UNUserNotificationCenter.current().setNotificationCategories(
            Set(ReminderID.categories(wording: wording) + categories))
    }

    /// Hands a response to the idle listeners, or else to the first responder that owns it.
    func handle(actionIdentifier: String, requestIdentifier: String) {
        if let answer = ReminderID.answer(actionIdentifier: actionIdentifier, requestIdentifier: requestIdentifier) {
            deliver(answer)
            return
        }
        for responder in responders.withLock({ $0 })
        where responder.respond(actionIdentifier: actionIdentifier, requestIdentifier: requestIdentifier) {
            return
        }
    }

    /// Hands an answer to whoever listens.
    func deliver(_ answer: IdleAnswer) {
        for listener in listeners.withLock({ Array($0.values) }) { listener.yield(answer) }
    }

    private func add(
        _ identifier: String, text: ReminderText, trigger: UNNotificationTrigger?, category: String? = nil
    ) async {
        let content = UNMutableNotificationContent()
        content.title = text.title
        content.body = text.body
        content.sound = .default
        if let category { content.categoryIdentifier = category }
        do {
            try await client.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        } catch {
            logger.error("Scheduling a notification failed: \(String(describing: error), privacy: .private)")
        }
    }
}

extension UserNotificationReminderCenter: UNUserNotificationCenterDelegate {
    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        handle(
            actionIdentifier: response.actionIdentifier, requestIdentifier: response.notification.request.identifier)
    }

    /// Show reminders while Chrono is frontmost too; the idle question has the window's alert as well.
    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
