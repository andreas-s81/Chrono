/// The daily check for missing holiday years (spec schedule D17 d).
public enum HolidayRefreshRules {
    /// The current and next year when the cache lacks them. At most one attempt a day; none without a region.
    public static func yearsToFetch(
        region: HolidayRegion?, cachedYears: Set<Int>, lastAttempt: DayKey?, today: DayKey
    ) -> [Int] {
        guard region != nil, lastAttempt != today else { return [] }
        return [today.year, today.year + 1].filter { !cachedYears.contains($0) }
    }
}
