/// The stores, handed to features as one value. Backed by SQLite in the app and by `InMemoryStores` in previews
/// and tests.
public struct Stores: Sendable {
    public let tags: any TagStore
    public let entries: any EntryStore
    public let activeSession: any ActiveSessionStore
    public let settings: any SettingsStore
    public let targetOverrides: any TargetOverrideStore
    public let holidays: any HolidayStore

    public init(
        tags: any TagStore, entries: any EntryStore, activeSession: any ActiveSessionStore,
        settings: any SettingsStore, targetOverrides: any TargetOverrideStore, holidays: any HolidayStore
    ) {
        self.tags = tags
        self.entries = entries
        self.activeSession = activeSession
        self.settings = settings
        self.targetOverrides = targetOverrides
        self.holidays = holidays
    }
}
