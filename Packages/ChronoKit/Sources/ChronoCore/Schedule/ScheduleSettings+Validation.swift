/// Why settings can't be saved.
public enum ScheduleValidationError: Error, Equatable, Sendable {
    case noActiveDays
    case weeklyTargetOutOfRange
    case dailyTargetOutOfRange(Weekday)
    /// Flexible days don't add up; `difference` is weekly target minus the sum (negative when over).
    case flexibleSumMismatch(difference: Duration)
    case flexibleDayNotActive(Weekday)
    case invalidCoreWindow
    case lunchOutOfRange
    /// The lunch break starts off the step, or doesn't lie inside the core window.
    case lunchStartOutOfRange
    case invalidRegion
    case defaultTitleTooLong
    case overtimeSeedOutOfRange
}

extension ScheduleSettings {
    /// Returns the settings unchanged, or throws the first rule broken (spec schedule D2–D5, D9, D16).
    public func validated() throws(ScheduleValidationError) -> ScheduleSettings {
        guard !activeDays.isEmpty else { throw .noActiveDays }
        guard ScheduleLimits.isValid(weeklyTarget, in: ScheduleLimits.weeklyTarget, step: ScheduleLimits.targetStep)
        else { throw .weeklyTargetOutOfRange }
        try validateDistribution()
        guard coreWindow.isValid else { throw .invalidCoreWindow }
        try validateLunch()
        if let region = holidays.region, !region.isValid { throw .invalidRegion }
        guard defaultTitle.count <= TimeEntry.maximumTitleLength else { throw .defaultTitleTooLong }
        guard ScheduleLimits.overtimeSeed.contains(overtimeSeed), overtimeSeed.components.attoseconds == 0 else {
            throw .overtimeSeedOutOfRange
        }
        return self
    }

    /// Whether `validated()` would pass.
    public var isValid: Bool {
        do {
            _ = try validated()
            return true
        } catch {
            return false
        }
    }

    private var orderedActiveDays: [Weekday] { Weekday.allCases.filter(activeDays.contains) }

    private func validateDistribution() throws(ScheduleValidationError) {
        switch distribution {
        case .even:
            let split = WorkweekRules.evenSplit(of: weeklyTarget, over: orderedActiveDays)
            if let day = orderedActiveDays.first(where: { (split[$0] ?? .zero) > ScheduleLimits.dailyTarget.upperBound }
            ) {
                throw .dailyTargetOutOfRange(day)
            }
        case .flexible(let days):
            try validateFlexible(days)
        }
    }

    private func validateFlexible(_ days: [Weekday: Duration]) throws(ScheduleValidationError) {
        if let extra = Weekday.allCases.first(where: { days[$0] != nil && !activeDays.contains($0) }) {
            throw .flexibleDayNotActive(extra)
        }
        for day in orderedActiveDays {
            guard let value = days[day],
                ScheduleLimits.isValid(value, in: ScheduleLimits.dailyTarget, step: ScheduleLimits.targetStep)
            else { throw .dailyTargetOutOfRange(day) }
        }
        let difference = weeklyTarget - days.values.reduce(.zero, +)
        guard difference == .zero else { throw .flexibleSumMismatch(difference: difference) }
    }

    private func validateLunch() throws(ScheduleValidationError) {
        let lunch = automation.lunch
        guard
            ScheduleLimits.isValid(
                lunch.deduction, in: ScheduleLimits.lunchDeduction, step: ScheduleLimits.lunchDeductionStep),
            ScheduleLimits.isValid(
                lunch.threshold, in: ScheduleLimits.lunchThreshold, step: ScheduleLimits.lunchThresholdStep)
        else { throw .lunchOutOfRange }
        // The break only matters while the rule is on; a window moved with it off needn't drag the break along.
        guard automation.lunchApplies else { return }
        let fits = lunch.start >= coreWindow.start && lunch.minutes.upperBound <= coreWindow.end.minutes
        guard lunch.start.minutes.isMultiple(of: ScheduleLimits.timeStepMinutes), fits else {
            throw .lunchStartOutOfRange
        }
    }
}
