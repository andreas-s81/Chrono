/// The edits the Schedule screen makes to a draft (spec schedule D2–D4, D9). Values stay in `ScheduleLimits`; the
/// rules that span days are left to `validated()`, which the screen shows.
extension ScheduleSettings {
    public var isFlexible: Bool {
        if case .flexible = distribution { return true }
        return false
    }

    /// The hours of every weekday as the draft stands.
    public func dailyHours(firstWeekday: Int) -> [Weekday: Duration] {
        WorkweekRules.dailyTargets(of: self, firstWeekday: firstWeekday)
    }

    /// Switches a day on or off. In Flexible, a new day starts with an average share.
    public mutating func setActive(_ day: Weekday, _ isActive: Bool) {
        if isActive { activeDays.insert(day) } else { activeDays.remove(day) }
        guard case .flexible(var days) = distribution else { return }
        days[day] = isActive ? Self.clamped(Self.roundedDown(WorkweekRules.averageDay(of: self))) : nil
        distribution = .flexible(days)
    }

    /// Adds or takes half an hour, staying within the weekly range.
    public mutating func stepWeeklyTarget(up: Bool) {
        let step = ScheduleLimits.targetStep
        let next = Self.roundedDown(weeklyTarget) + (up ? step : .zero - step)
        weeklyTarget = min(max(next, ScheduleLimits.weeklyTarget.lowerBound), ScheduleLimits.weeklyTarget.upperBound)
    }

    /// Sets one day's hours in Flexible, within the daily range; ignored in Even.
    public mutating func setHours(_ hours: Duration, for day: Weekday) {
        guard case .flexible(var days) = distribution, activeDays.contains(day) else { return }
        days[day] = Self.clamped(hours)
        distribution = .flexible(days)
    }

    /// Even → Flexible seeds the days with the even split in half hours (earlier days get the leftover), so they
    /// add up to the weekly target. Flexible → Even drops the per-day values.
    public mutating func setFlexible(_ isFlexible: Bool, firstWeekday: Int) {
        guard isFlexible != self.isFlexible else { return }
        guard isFlexible else {
            distribution = .even
            return
        }
        let days = WorkweekRules.orderedActiveDays(of: self, firstWeekday: firstWeekday)
        let step = ScheduleLimits.targetStep.wholeSeconds
        let halfHours = WorkweekRules.evenSplit(of: .seconds(weeklyTarget.wholeSeconds / step), over: days)
        distribution = .flexible(halfHours.mapValues { Self.clamped(.seconds($0.wholeSeconds * step)) })
    }

    private static func roundedDown(_ duration: Duration) -> Duration {
        let step = ScheduleLimits.targetStep.wholeSeconds
        return .seconds(duration.wholeSeconds / step * step)
    }

    private static func clamped(_ day: Duration) -> Duration {
        min(max(day, ScheduleLimits.dailyTarget.lowerBound), ScheduleLimits.dailyTarget.upperBound)
    }
}
