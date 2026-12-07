import ChronoCore
import UserNotifications

/// The few things Chrono asks of the notification system, so the reminder center can be tested without it:
/// `UNUserNotificationCenter` only works inside an app bundle.
protocol NotificationClient: Sendable {
    func authorization() async -> ReminderAuthorization
    func requestAuthorization() async throws -> Bool
    func add(_ request: UNNotificationRequest) async throws
    func pendingIdentifiers() async -> [String]
    func removePending(_ identifiers: [String])
    func removeDelivered(prefix: String) async
}

extension NotificationClient {
    /// Shows `text` with the default sound, at `trigger` (`nil`: now).
    func add(_ identifier: String, text: ReminderText, trigger: UNNotificationTrigger?, category: String?)
        async throws
    {
        let content = UNMutableNotificationContent()
        content.title = text.title
        content.body = text.body
        content.sound = .default
        if let category { content.categoryIdentifier = category }
        try await add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}

/// The real notification system. It asks for the shared center on every use and never in a unit test.
struct SystemNotificationClient: NotificationClient {
    private var center: UNUserNotificationCenter { .current() }

    func authorization() async -> ReminderAuthorization {
        Self.authorization(of: await center.notificationSettings().authorizationStatus)
    }

    /// Provisional and ephemeral permission deliver too, so they count as authorized.
    static func authorization(of status: UNAuthorizationStatus) -> ReminderAuthorization {
        switch status {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: .authorized
        }
    }

    func requestAuthorization() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .sound])
    }

    func add(_ request: UNNotificationRequest) async throws {
        try await center.add(request)
    }

    func pendingIdentifiers() async -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
    }

    func removePending(_ identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func removeDelivered(prefix: String) async {
        let identifiers = await center.deliveredNotifications().map(\.request.identifier)
            .filter { $0.hasPrefix(prefix) }
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}
