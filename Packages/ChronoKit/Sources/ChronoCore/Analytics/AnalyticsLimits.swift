import Foundation

/// The analytics screen's named numbers (spec analytics, NFR MN2).
public enum AnalyticsLimits {
    /// The peak work window (D5) and the steps it slides in.
    public static let peakWindow = Duration.minutes(150)
    public static let binMinutes = 30
    public static let binsPerDay = 48
    /// Weeks the heatmap shows (D10).
    public static let heatmapWeeks = 12
    /// The Overtime card's months, ending with the current one (D21).
    public static let overtimeMonths = 12
    /// A day logging less than each of these has the level of its index; a day at or above the last has the top
    /// level (D10): none, under 2 h, under 4 h, under 8 h, 8 h or more.
    public static let heatmapBounds: [Duration] = [.hours(2), .hours(4), .hours(8)]
    /// The share of its target a day needs to count for the streak (D11).
    public static let streakShare = 0.5
    public static let streakLookbackDays = 366
    /// Categories listed before the rest become "Other" (D8).
    public static let donutRows = 5
    /// Consistency scores at which the words change (D6).
    public static let consistentFrom = 80
    public static let buildingFrom = 50
    /// Where the day starts for "Morning", "Afternoon" and "Evening" (D5), in minutes.
    public static let afternoonStart = 12 * ClockUnits.minutesPerHour
    public static let eveningStart = 17 * ClockUnits.minutesPerHour
}

/// The ranges the screen offers (D1).
public enum AnalyticsRange: String, CaseIterable, Sendable, Identifiable {
    case sevenDays, thirtyDays, ninetyDays, yearToDate

    public var id: String { rawValue }

    /// The default (D1).
    public static let standard = AnalyticsRange.thirtyDays

    /// Days in a fixed range; `nil` for the year to date.
    var length: Int? {
        switch self {
        case .sevenDays: 7
        case .thirtyDays: 30
        case .ninetyDays: 90
        case .yearToDate: nil
        }
    }
}
