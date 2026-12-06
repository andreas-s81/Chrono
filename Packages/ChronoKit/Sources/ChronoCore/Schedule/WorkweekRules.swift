/// How the weekly target becomes a target per weekday (spec schedule D3).
public enum WorkweekRules {
    /// The even split, in whole seconds. Leftover seconds go one each to the earliest of `days`, so the days
    /// always add up to the weekly target exactly.
    public static func evenSplit(of weekly: Duration, over days: [Weekday]) -> [Weekday: Duration] {
        guard !days.isEmpty else { return [:] }
        let (share, leftover) = weekly.wholeSeconds.quotientAndRemainder(dividingBy: Int64(days.count))
        return Dictionary(
            uniqueKeysWithValues: days.enumerated().map { index, day in
                (day, Duration.seconds(share + (Int64(index) < leftover ? 1 : 0)))
            })
    }

    /// The active days in the order the calendar's week runs.
    public static func orderedActiveDays(of settings: ScheduleSettings, firstWeekday: Int) -> [Weekday] {
        Weekday.ordered(firstWeekday: firstWeekday).filter(settings.activeDays.contains)
    }

    /// Every weekday's target; inactive days get zero.
    public static func dailyTargets(of settings: ScheduleSettings, firstWeekday: Int) -> [Weekday: Duration] {
        let active = orderedActiveDays(of: settings, firstWeekday: firstWeekday)
        var targets = Dictionary(uniqueKeysWithValues: Weekday.allCases.map { ($0, Duration.zero) })
        switch settings.distribution {
        case .even:
            targets.merge(evenSplit(of: settings.weeklyTarget, over: active)) { _, share in share }
        case .flexible(let days):
            for day in active { targets[day] = days[day] ?? .zero }
        }
        return targets
    }

    /// The target of an average active day.
    public static func averageDay(of settings: ScheduleSettings) -> Duration {
        settings.activeDays.isEmpty
            ? .zero : .seconds(settings.weeklyTarget.wholeSeconds / Int64(settings.activeDays.count))
    }
}
