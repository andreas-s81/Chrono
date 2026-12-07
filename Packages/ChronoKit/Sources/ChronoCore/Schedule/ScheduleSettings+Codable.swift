/// The stored form of the settings. It is user data once saved, so it is written out here instead of left to the
/// compiler: durations as whole seconds or minutes, weekdays as names. `ScheduleSettingsTests` pins it; changing it
/// needs code that still reads the old form.
extension ScheduleSettings: Codable {
    private struct Stored: Codable {
        struct Lunch: Codable {
            var deductionMinutes: Int64
            var thresholdMinutes: Int64
            /// Minutes after midnight; absent when it is the default, and in what older versions stored.
            var startMinutes: Int?
            /// Absent when on, and in what older versions stored.
            var isEnabled: Bool?
            /// Absent when `ask`, and in what older versions stored.
            var mode: String?
        }
        struct Automatic: Codable {
            var isEnabled: Bool
            var lunch: Lunch
            var idleThresholdMinutes: Int
            var rhythm: String
        }
        struct Window: Codable {
            var startMinutes: Int
            var endMinutes: Int
        }
        struct Holiday: Codable {
            var region: HolidayRegion?
            var adjustsQuota: Bool
        }
        var activeDays: [Weekday]
        var weeklyTargetSeconds: Int64
        /// Present only for the flexible distribution, keyed by weekday name.
        var flexibleDaySeconds: [String: Int64]?
        var coreWindow: Window
        var automation: Automatic
        var holidays: Holiday
        /// Absent when blank, and in what older versions stored.
        var defaultTitle: String?
        /// Whole seconds; absent when zero, and in what older versions stored.
        var overtimeSeedSeconds: Int64?
    }

    public init(from decoder: any Decoder) throws {
        let stored = try Stored(from: decoder)
        guard let idle = IdleThreshold(rawValue: stored.automation.idleThresholdMinutes),
            let rhythm = BreakRhythm(rawValue: stored.automation.rhythm),
            let lunchMode = LunchMode(rawValue: stored.automation.lunch.mode ?? LunchMode.ask.rawValue)
        else { throw Self.corrupted(decoder, "unknown idle threshold, rhythm or lunch mode") }
        let distribution = try stored.flexibleDaySeconds.map { days in
            Distribution.flexible(try Self.weekdays(days, decoder))
        }
        self.init(
            activeDays: Set(stored.activeDays), weeklyTarget: .seconds(stored.weeklyTargetSeconds),
            distribution: distribution ?? .even,
            coreWindow: CoreWindow(
                start: TimeOfDay(minutes: stored.coreWindow.startMinutes),
                end: TimeOfDay(minutes: stored.coreWindow.endMinutes)),
            automation: Automation(
                isEnabled: stored.automation.isEnabled,
                lunch: LunchRule(
                    deduction: .minutes(stored.automation.lunch.deductionMinutes),
                    threshold: .minutes(stored.automation.lunch.thresholdMinutes),
                    start: stored.automation.lunch.startMinutes.map { TimeOfDay(minutes: $0) }
                        ?? ScheduleLimits.defaultLunchStart,
                    isEnabled: stored.automation.lunch.isEnabled ?? true, mode: lunchMode),
                idleThreshold: idle, rhythm: rhythm),
            holidays: HolidaySettings(region: stored.holidays.region, adjustsQuota: stored.holidays.adjustsQuota),
            defaultTitle: stored.defaultTitle ?? "", overtimeSeed: .seconds(stored.overtimeSeedSeconds ?? 0))
    }

    public func encode(to encoder: any Encoder) throws {
        var flexible: [String: Int64]?
        if case .flexible(let days) = distribution {
            flexible = Dictionary(
                uniqueKeysWithValues: days.map { (String(describing: $0.key), $0.value.wholeSeconds) })
        }
        let stored = Stored(
            activeDays: Weekday.allCases.filter(activeDays.contains),
            weeklyTargetSeconds: weeklyTarget.wholeSeconds, flexibleDaySeconds: flexible,
            coreWindow: .init(startMinutes: coreWindow.start.minutes, endMinutes: coreWindow.end.minutes),
            automation: .init(
                isEnabled: automation.isEnabled,
                lunch: .init(
                    deductionMinutes: automation.lunch.deduction.wholeMinutes,
                    thresholdMinutes: automation.lunch.threshold.wholeMinutes,
                    startMinutes: automation.lunch.start == ScheduleLimits.defaultLunchStart
                        ? nil : automation.lunch.start.minutes,
                    isEnabled: automation.lunch.isEnabled ? nil : false,
                    mode: automation.lunch.mode == .ask ? nil : automation.lunch.mode.rawValue),
                idleThresholdMinutes: automation.idleThreshold.rawValue, rhythm: automation.rhythm.rawValue),
            holidays: .init(region: holidays.region, adjustsQuota: holidays.adjustsQuota),
            defaultTitle: defaultTitle.isEmpty ? nil : defaultTitle,
            overtimeSeedSeconds: overtimeSeed == .zero ? nil : overtimeSeed.wholeSeconds)
        try stored.encode(to: encoder)
    }

    private static func weekdays(_ stored: [String: Int64], _ decoder: any Decoder) throws -> [Weekday: Duration] {
        var days: [Weekday: Duration] = [:]
        for (name, seconds) in stored {
            guard let day = Weekday.allCases.first(where: { String(describing: $0) == name }) else {
                throw corrupted(decoder, "unknown weekday \(name)")
            }
            days[day] = .seconds(seconds)
        }
        return days
    }

    private static func corrupted(_ decoder: any Decoder, _ reason: String) -> DecodingError {
        .dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: reason))
    }
}
