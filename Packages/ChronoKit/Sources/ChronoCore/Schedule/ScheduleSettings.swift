/// How the weekly target spreads over the active days (spec schedule D3).
public enum Distribution: Sendable, Equatable {
    /// Each active day gets the same share; computed, never stored.
    case even
    /// One value per active day, summing to the weekly target.
    case flexible([Weekday: Duration])
}

/// Everything on the Schedule & Workweek screen, stored as one JSON value so a save is atomic (D1).
public struct ScheduleSettings: Sendable, Equatable {
    public var activeDays: Set<Weekday>
    public var weeklyTarget: Duration
    public var distribution: Distribution
    public var coreWindow: CoreWindow
    public var automation: Automation
    public var holidays: HolidaySettings
    /// The title a new entry or session gets when none was typed; blank means the built-in "Work" (D24).
    public var defaultTitle: String
    /// Overtime from before Chrono, added to the balance; negative for time owed (D25).
    public var overtimeSeed: Duration

    public init(
        activeDays: Set<Weekday>, weeklyTarget: Duration, distribution: Distribution, coreWindow: CoreWindow,
        automation: Automation, holidays: HolidaySettings, defaultTitle: String = "", overtimeSeed: Duration = .zero
    ) {
        self.defaultTitle = defaultTitle
        self.overtimeSeed = overtimeSeed
        self.activeDays = activeDays
        self.weeklyTarget = weeklyTarget
        self.distribution = distribution
        self.coreWindow = coreWindow
        self.automation = automation
        self.holidays = holidays
    }
}

extension SettingKey {
    /// Where `ScheduleSettings` is stored.
    public static let schedule = SettingKey("schedule.settings")
}
