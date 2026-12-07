/// The ranges, steps and presets of the schedule (spec schedule D4, D5, D9, D20; NFR MN2).
public enum ScheduleLimits {
    public static let weeklyTarget = Duration.minutes(30)...Duration.hours(112)
    public static let dailyTarget = Duration.minutes(30)...Duration.hours(16)
    /// Targets are set in half hours.
    public static let targetStep = Duration.minutes(30)
    public static let weeklyPresets: [Duration] = [.hours(35), .minutes(2_250), .hours(40), .hours(45)]
    public static let timeStepMinutes = 15
    public static let minutesPerDay = ClockUnits.minutesPerDay
    public static let lunchDeduction = Duration.minutes(15)...Duration.minutes(90)
    public static let lunchDeductionStep = Duration.minutes(5)
    public static let lunchThreshold = Duration.hours(3)...Duration.hours(8)
    public static let lunchThresholdStep = Duration.minutes(30)
    /// The chips of the lunch dialog (D33); a stored value outside them shows as one more chip.
    public static let lunchThresholdPresets: [Duration] = [.hours(4), .hours(5), .hours(6)]
    public static let lunchDeductionPresets: [Duration] = [.minutes(30), .minutes(45), .minutes(60)]
    /// Where the lunch break sits in a default workday, unless set otherwise.
    public static let defaultLunchStart = TimeOfDay(hour: 12)
    /// The overtime seed, either way (D25).
    public static let overtimeSeed = Duration.zero - overtimeSeedLimit...overtimeSeedLimit
    private static let overtimeSeedLimit = Duration.hours(1_000)
    /// A per-day override may also be zero.
    public static let targetOverride = Duration.zero...Duration.hours(16)

    /// Whether `value` lies in `range` and is a whole number of `step`s.
    public static func isValid(_ value: Duration, in range: ClosedRange<Duration>, step: Duration) -> Bool {
        range.contains(value) && value.components.attoseconds == 0
            && value.wholeSeconds.isMultiple(of: step.wholeSeconds)
    }
}

/// What a Mac with no saved schedule uses (spec schedule "Domain Model").
public enum ScheduleDefaults {
    public static let settings = ScheduleSettings(
        activeDays: [.monday, .tuesday, .wednesday, .thursday, .friday],
        weeklyTarget: .hours(40),
        distribution: .even,
        coreWindow: CoreWindow(start: TimeOfDay(hour: 9), end: TimeOfDay(hour: 17, minute: 30)),
        automation: Automation(
            isEnabled: true, lunch: LunchRule(deduction: .minutes(45), threshold: .hours(5)), idleThreshold: .five,
            rhythm: .standard),
        holidays: HolidaySettings(region: nil, adjustsQuota: false))
}
