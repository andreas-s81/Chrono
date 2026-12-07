import Foundation
import os

/// The app's one notification permission (spec schedule D14, automation D4). Every screen reads and requests it here,
/// and everything that schedules notifications follows `updates()`, so permission given anywhere, in a card or in
/// System Settings, reaches the break reminders and the nudges alike.
public actor NotificationAccess {
    private let center: any ReminderCenter
    private var known: ReminderAuthorization?
    private var subscribers: [UUID: AsyncStream<ReminderAuthorization>.Continuation] = [:]
    private let logger = LogCategory.schedule.logger

    public init(center: any ReminderCenter) {
        self.center = center
    }

    /// Reads the permission again: at launch, and when Chrono becomes active (it may have changed in System
    /// Settings).
    @discardableResult
    public func refresh() async -> ReminderAuthorization {
        publish(await center.authorization())
    }

    /// Asks macOS, if the user hasn't been asked. Only ever from a user action (schedule D14).
    @discardableResult
    public func request() async -> ReminderAuthorization {
        _ = await refresh()
        let result = publish(await center.requestAuthorization())
        logger.notice("Notification permission: \(String(describing: result), privacy: .public)")
        return result
    }

    /// Each change of the permission, from now on (not the current value).
    public func updates() -> AsyncStream<ReminderAuthorization> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<ReminderAuthorization>.makeStream()
        subscribers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { await self?.unsubscribe(id) }
        }
        return stream
    }

    /// The number of open `updates()` streams.
    public var subscriberCount: Int { subscribers.count }

    private func publish(_ new: ReminderAuthorization) -> ReminderAuthorization {
        defer { known = new }
        guard let known, known != new else { return new }
        for continuation in subscribers.values { continuation.yield(new) }
        return new
    }

    private func unsubscribe(_ id: UUID) {
        subscribers[id] = nil
    }
}
