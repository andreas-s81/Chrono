import ChronoCore
import Foundation
import Observation

/// The Nudges card's switches (spec automation D4, D13). They apply and save at once, apart from the schedule
/// screen's Save. One instance for the app's lifetime.
@MainActor
@Observable
public final class NudgesCardViewModel {
    public private(set) var settings = NudgeSettings.defaults
    public private(set) var authorization = ReminderAuthorization.notDetermined
    public private(set) var failure: String?

    private let store: any SettingsStore
    private let access: NotificationAccess
    private let logger = LogCategory.automation.logger

    /// `access` is the app's one notification permission, shared with the schedule screen and the automations.
    public init(store: any SettingsStore, access: NotificationAccess) {
        self.store = store
        self.access = access
    }

    /// D4: a nudge is on but notifications were refused.
    public var showsPermissionRow: Bool { (settings.morning || settings.evening) && authorization == .denied }

    /// Reads the switches and the permission. Missing or unreadable means both on; a bad value stays stored.
    public func load() async {
        let loaded = await NudgeSettings.load(from: store)
        settings = loaded.settings
        if loaded.isUnreadable { logger.error("The nudge switches can't be read; both are on") }
        authorization = await access.refresh()
    }

    /// Loads, then follows the permission as it changes elsewhere (the schedule screen, System Settings) until
    /// cancelled; called from the card's `.task`.
    public func run() async {
        let updates = await access.updates()
        await load()
        for await new in updates { authorization = new }
    }

    public func setMorning(_ isOn: Bool) async {
        var new = settings
        new.morning = isOn
        await apply(new, turningOn: isOn)
    }

    public func setEvening(_ isOn: Bool) async {
        var new = settings
        new.evening = isOn
        await apply(new, turningOn: isOn)
    }

    private func apply(_ new: NudgeSettings, turningOn: Bool) async {
        guard new != settings else { return }
        settings = new
        do {
            try await store.setValue(new, for: .automationNudges)
            failure = nil
            logger.notice("Nudges: morning \(new.morning, privacy: .public), evening \(new.evening, privacy: .public)")
        } catch {
            failure = NudgeStrings.saveFailed(ErrorStrings.reason(error))
            logger.error("Saving the nudge switches failed: \(String(describing: error), privacy: .private)")
        }
        // Only from the user's own switch, never at launch (D4).
        guard turningOn, authorization == .notDetermined else { return }
        authorization = await access.request()
    }
}
